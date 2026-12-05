import { createClient } from "@supabase/supabase-js";
import { randomUUID } from "node:crypto";
import { existsSync } from "node:fs";
import { createRequire } from "node:module";
const require = createRequire(import.meta.url);
class SqliteVaultBackend {
    mode = "sqlite";
    db;
    userId;
    constructor(dbPath, userId = "guest") {
        const { DatabaseSync } = require("node:sqlite");
        this.db = new DatabaseSync(dbPath);
        this.userId = userId;
    }
    hasTable(name) {
        const row = this.db
            .prepare("SELECT name FROM sqlite_master WHERE type='table' AND name=?")
            .get(name);
        return Boolean(row);
    }
    async search(query, limit = 15) {
        const pattern = `%${query}%`;
        const hits = [];
        if (this.hasTable("materials")) {
            const rows = this.db
                .prepare(`SELECT id, title, type, description, content, folder_id, created_at
           FROM materials
           WHERE (title LIKE ? OR description LIKE ? OR content LIKE ?)
           LIMIT ?`)
                .all(pattern, pattern, pattern, limit);
            for (const r of rows) {
                const snippet = String(r.content || r.description || "").slice(0, 400);
                hits.push({
                    id: `material:${r.id}`,
                    title: String(r.title || "Untitled Material"),
                    text: snippet,
                    url: `studyvault://material/${r.id}`,
                    metadata: {
                        kind: "material",
                        type: r.type,
                        folder_id: r.folder_id,
                        created_at: r.created_at,
                    },
                });
            }
        }
        if (this.hasTable("notes")) {
            const rows = this.db
                .prepare(`SELECT id, title, content, folder_id, updated_at
           FROM notes
           WHERE (title LIKE ? OR content LIKE ?)
           LIMIT ?`)
                .all(pattern, pattern, limit);
            for (const r of rows) {
                hits.push({
                    id: `note:${r.id}`,
                    title: String(r.title || "Untitled Note"),
                    text: String(r.content || "").slice(0, 400),
                    url: `studyvault://note/${r.id}`,
                    metadata: {
                        kind: "note",
                        folder_id: r.folder_id,
                        updated_at: r.updated_at,
                    },
                });
            }
        }
        if (this.hasTable("document_chunks")) {
            const rows = this.db
                .prepare(`SELECT id, material_id, page_number, chunk_index, text
           FROM document_chunks
           WHERE text LIKE ?
           LIMIT ?`)
                .all(pattern, limit);
            for (const r of rows) {
                hits.push({
                    id: `chunk:${r.id}`,
                    title: `Document Excerpt (Page ${r.page_number ?? 1})`,
                    text: String(r.text || "").slice(0, 500),
                    url: `studyvault://material/${r.material_id}#page=${r.page_number ?? 1}`,
                    metadata: {
                        kind: "document_chunk",
                        material_id: r.material_id,
                        page_number: r.page_number,
                        chunk_index: r.chunk_index,
                    },
                });
            }
        }
        return hits.slice(0, limit);
    }
    async fetch(id) {
        const [prefix, rawId] = id.includes(":") ? id.split(":", 2) : ["", id];
        if ((!prefix || prefix === "material") && this.hasTable("materials")) {
            const row = this.db
                .prepare("SELECT * FROM materials WHERE id = ?")
                .get(rawId);
            if (row) {
                let fullText = String(row.content || row.description || "");
                if (!fullText && this.hasTable("document_chunks")) {
                    const chunks = this.db
                        .prepare("SELECT page_number, text FROM document_chunks WHERE material_id = ? ORDER BY page_number, chunk_index LIMIT 50")
                        .all(rawId);
                    fullText = chunks
                        .map((c) => `[Page ${c.page_number ?? 1}]\n${c.text}`)
                        .join("\n\n");
                }
                return {
                    id: `material:${row.id}`,
                    title: String(row.title || "Untitled Material"),
                    text: fullText || "(No extracted text available)",
                    url: `studyvault://material/${row.id}`,
                    metadata: { ...row },
                };
            }
        }
        if ((!prefix || prefix === "note") && this.hasTable("notes")) {
            const row = this.db.prepare("SELECT * FROM notes WHERE id = ?").get(rawId);
            if (row) {
                return {
                    id: `note:${row.id}`,
                    title: String(row.title || "Untitled Note"),
                    text: String(row.content || ""),
                    url: `studyvault://note/${row.id}`,
                    metadata: { ...row },
                };
            }
        }
        if ((!prefix || prefix === "chunk") && this.hasTable("document_chunks")) {
            const row = this.db
                .prepare("SELECT * FROM document_chunks WHERE id = ?")
                .get(rawId);
            if (row) {
                return {
                    id: `chunk:${row.id}`,
                    title: `Document Excerpt (Page ${row.page_number ?? 1})`,
                    text: String(row.text || ""),
                    url: `studyvault://material/${row.material_id}#page=${row.page_number ?? 1}`,
                    metadata: { ...row },
                };
            }
        }
        return null;
    }
    async listFolders(parentId) {
        if (!this.hasTable("folders"))
            return [];
        if (parentId) {
            return this.db
                .prepare("SELECT * FROM folders WHERE parent_id = ? ORDER BY name")
                .all(parentId);
        }
        return this.db.prepare("SELECT * FROM folders ORDER BY name").all();
    }
    async listMaterials(options) {
        if (!this.hasTable("materials"))
            return [];
        const clauses = [];
        const params = [];
        if (options?.folderId) {
            clauses.push("folder_id = ?");
            params.push(options.folderId);
        }
        if (options?.type) {
            clauses.push("type = ?");
            params.push(options.type);
        }
        const where = clauses.length ? `WHERE ${clauses.join(" AND ")}` : "";
        const limit = options?.limit ?? 30;
        params.push(limit);
        return this.db
            .prepare(`SELECT id, title, type, folder_id, indexing_status, created_at, updated_at FROM materials ${where} ORDER BY updated_at DESC LIMIT ?`)
            .all(...params);
    }
    async createNote(input) {
        if (!this.hasTable("notes")) {
            throw new Error("SQLite table 'notes' does not exist.");
        }
        const id = randomUUID();
        const now = new Date().toISOString();
        this.db
            .prepare(`INSERT INTO notes (id, user_id, folder_id, title, content, created_at, updated_at, sync_status)
         VALUES (?, ?, ?, ?, ?, ?, ?, 'pending')`)
            .run(id, this.userId, input.folderId ?? null, input.title, input.content, now, now);
        return { id, title: input.title, folder_id: input.folderId ?? null, created_at: now };
    }
    async listFlashcards(topic, limit = 30) {
        if (!this.hasTable("flashcards"))
            return [];
        if (topic) {
            return this.db
                .prepare("SELECT * FROM flashcards WHERE topic LIKE ? LIMIT ?")
                .all(`%${topic}%`, limit);
        }
        return this.db.prepare("SELECT * FROM flashcards LIMIT ?").all(limit);
    }
    async createFlashcard(input) {
        if (!this.hasTable("flashcards")) {
            throw new Error("SQLite table 'flashcards' does not exist.");
        }
        const id = randomUUID();
        const now = new Date().toISOString();
        this.db
            .prepare(`INSERT INTO flashcards (id, user_id, folder_id, topic, front, back, mastery_level, created_at)
         VALUES (?, ?, ?, ?, ?, ?, 0, ?)`)
            .run(id, this.userId, input.folderId ?? null, input.topic, input.front, input.back, now);
        return { id, topic: input.topic, front: input.front, back: input.back, created_at: now };
    }
    async listExamGoals() {
        if (!this.hasTable("exam_goals"))
            return [];
        return this.db.prepare("SELECT * FROM exam_goals").all();
    }
    async getStats() {
        const count = (table) => this.hasTable(table)
            ? (this.db.prepare(`SELECT COUNT(*) AS c FROM ${table}`).get()?.c ?? 0)
            : 0;
        return {
            backend: "sqlite",
            folders: count("folders"),
            materials: count("materials"),
            notes: count("notes"),
            document_chunks: count("document_chunks"),
            flashcards: count("flashcards"),
            exam_goals: count("exam_goals"),
        };
    }
}
class SupabaseVaultBackend {
    mode = "supabase";
    client;
    userId;
    constructor(url, key, userId) {
        this.client = createClient(url, key);
        this.userId = userId;
    }
    async search(query, limit = 15) {
        const hits = [];
        const safeQ = query.replace(/[%_]/g, "");
        const { data: materials } = await this.client
            .from("materials")
            .select("id, title, type, description, content, folder_id, created_at")
            .or(`title.ilike.%${safeQ}%,description.ilike.%${safeQ}%,content.ilike.%${safeQ}%`)
            .limit(limit);
        for (const r of materials ?? []) {
            hits.push({
                id: `material:${r.id}`,
                title: String(r.title || "Untitled Material"),
                text: String(r.content || r.description || "").slice(0, 400),
                url: `studyvault://material/${r.id}`,
                metadata: { kind: "material", type: r.type, folder_id: r.folder_id },
            });
        }
        const { data: notes } = await this.client
            .from("notes")
            .select("id, title, content, folder_id, updated_at")
            .or(`title.ilike.%${safeQ}%,content.ilike.%${safeQ}%`)
            .limit(limit);
        for (const r of notes ?? []) {
            hits.push({
                id: `note:${r.id}`,
                title: String(r.title || "Untitled Note"),
                text: String(r.content || "").slice(0, 400),
                url: `studyvault://note/${r.id}`,
                metadata: { kind: "note", folder_id: r.folder_id, updated_at: r.updated_at },
            });
        }
        return hits.slice(0, limit);
    }
    async fetch(id) {
        const [prefix, rawId] = id.includes(":") ? id.split(":", 2) : ["", id];
        if (!prefix || prefix === "material") {
            const { data } = await this.client
                .from("materials")
                .select("*")
                .eq("id", rawId)
                .maybeSingle();
            if (data) {
                return {
                    id: `material:${data.id}`,
                    title: String(data.title || "Untitled Material"),
                    text: String(data.content || data.description || "(No text content)"),
                    url: `studyvault://material/${data.id}`,
                    metadata: data,
                };
            }
        }
        if (!prefix || prefix === "note") {
            const { data } = await this.client
                .from("notes")
                .select("*")
                .eq("id", rawId)
                .maybeSingle();
            if (data) {
                return {
                    id: `note:${data.id}`,
                    title: String(data.title || "Untitled Note"),
                    text: String(data.content || ""),
                    url: `studyvault://note/${data.id}`,
                    metadata: data,
                };
            }
        }
        return null;
    }
    async listFolders(parentId) {
        let q = this.client.from("folders").select("*").order("name");
        if (parentId)
            q = q.eq("parent_id", parentId);
        const { data, error } = await q;
        if (error)
            throw new Error(error.message);
        return data ?? [];
    }
    async listMaterials(options) {
        let q = this.client
            .from("materials")
            .select("id, title, type, folder_id, indexing_status, created_at, updated_at")
            .order("updated_at", { ascending: false })
            .limit(options?.limit ?? 30);
        if (options?.folderId)
            q = q.eq("folder_id", options.folderId);
        if (options?.type)
            q = q.eq("type", options.type);
        const { data, error } = await q;
        if (error)
            throw new Error(error.message);
        return data ?? [];
    }
    async createNote(input) {
        const id = randomUUID();
        const now = new Date().toISOString();
        const row = {
            id,
            ...(this.userId ? { user_id: this.userId } : {}),
            folder_id: input.folderId ?? null,
            title: input.title,
            content: input.content,
            created_at: now,
            updated_at: now,
        };
        const { data, error } = await this.client.from("notes").insert(row).select().single();
        if (error)
            throw new Error(error.message);
        return data;
    }
    async listFlashcards(topic, limit = 30) {
        let q = this.client.from("flashcards").select("*").limit(limit);
        if (topic)
            q = q.ilike("topic", `%${topic}%`);
        const { data, error } = await q;
        if (error)
            throw new Error(error.message);
        return data ?? [];
    }
    async createFlashcard(input) {
        const id = randomUUID();
        const now = new Date().toISOString();
        const row = {
            id,
            ...(this.userId ? { user_id: this.userId } : {}),
            folder_id: input.folderId ?? null,
            topic: input.topic,
            front: input.front,
            back: input.back,
            mastery_level: 0,
            created_at: now,
        };
        const { data, error } = await this.client
            .from("flashcards")
            .insert(row)
            .select()
            .single();
        if (error)
            throw new Error(error.message);
        return data;
    }
    async listExamGoals() {
        const { data, error } = await this.client.from("exam_goals").select("*");
        if (error)
            throw new Error(error.message);
        return data ?? [];
    }
    async getStats() {
        const tables = ["folders", "materials", "notes", "flashcards", "exam_goals"];
        const counts = { backend: "supabase" };
        for (const t of tables) {
            const { count } = await this.client
                .from(t)
                .select("*", { count: "exact", head: true });
            counts[t] = count ?? 0;
        }
        return counts;
    }
}
class UnconfiguredVaultBackend {
    mode = "unconfigured";
    fail() {
        throw new Error("Study Vault backend is not configured. Set STUDY_VAULT_DB_PATH (SQLite) or SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY/SUPABASE_ANON_KEY.");
    }
    async search() { return this.fail(); }
    async fetch() { return this.fail(); }
    async listFolders() { return this.fail(); }
    async listMaterials() { return this.fail(); }
    async createNote() { return this.fail(); }
    async listFlashcards() { return this.fail(); }
    async createFlashcard() { return this.fail(); }
    async listExamGoals() { return this.fail(); }
    async getStats() {
        return {
            backend: "unconfigured",
            hint: "Set STUDY_VAULT_DB_PATH or SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY",
        };
    }
}
export function createVaultBackend() {
    const dbPath = process.env.STUDY_VAULT_DB_PATH;
    if (dbPath && existsSync(dbPath)) {
        return new SqliteVaultBackend(dbPath, process.env.STUDY_VAULT_USER_ID || "guest");
    }
    const supabaseUrl = process.env.SUPABASE_URL;
    const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SUPABASE_ANON_KEY;
    if (supabaseUrl && supabaseKey) {
        return new SupabaseVaultBackend(supabaseUrl, supabaseKey, process.env.STUDY_VAULT_USER_ID);
    }
    return new UnconfiguredVaultBackend();
}
