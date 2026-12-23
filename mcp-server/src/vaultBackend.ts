import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { randomUUID } from "node:crypto";
import { existsSync, statSync } from "node:fs";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const SUPABASE_TIMEOUT_MS = 15_000;
const ALLOWED_TABLES = new Set([
  "folders",
  "materials",
  "notes",
  "document_chunks",
  "flashcards",
  "exam_goals",
]);

function escapeLike(value: string): string {
  return value.replace(/[\\%_]/g, "\\$&");
}

function sanitizePostgrestSearchTerm(value: string): string {
  return value
    .replace(/[\\%_(),.*":]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function clampLimit(limit: number | undefined, fallback: number, max = 100): number {
  if (typeof limit !== "number" || !Number.isFinite(limit)) return fallback;
  return Math.min(Math.max(Math.trunc(limit), 1), max);
}

function parseItemId(id: string): { prefix: string; rawId: string } {
  const colonIdx = id.indexOf(":");
  if (colonIdx < 0) return { prefix: "", rawId: id };
  return {
    prefix: id.slice(0, colonIdx),
    rawId: id.slice(colonIdx + 1),
  };
}

function fetchWithTimeout(
  input: Parameters<typeof fetch>[0],
  init?: Parameters<typeof fetch>[1]
): Promise<Response> {
  const timeoutSignal = AbortSignal.timeout(SUPABASE_TIMEOUT_MS);
  const signal = init?.signal
    ? AbortSignal.any([init.signal, timeoutSignal])
    : timeoutSignal;
  return fetch(input, { ...init, signal });
}

function validateSupabaseUrl(rawUrl: string): string {
  let parsed: URL;
  try {
    parsed = new URL(rawUrl);
  } catch {
    throw new Error("Invalid SUPABASE_URL.");
  }
  if (parsed.protocol !== "https:" && parsed.protocol !== "http:") {
    throw new Error("SUPABASE_URL must use https:// or http://.");
  }
  const isLoopback =
    parsed.hostname === "127.0.0.1" ||
    parsed.hostname === "localhost" ||
    parsed.hostname === "::1" ||
    parsed.hostname === "[::1]";
  if (parsed.protocol === "http:" && !isLoopback) {
    console.warn(
      `[study-vault-mcp] WARNING: SUPABASE_URL uses insecure http:// for non-loopback host "${parsed.hostname}".`
    );
  }
  return rawUrl;
}

export interface SearchHit {
  id: string;
  title: string;
  text: string;
  url: string;
  metadata: Record<string, unknown>;
}

export interface VaultBackend {
  readonly mode: "sqlite" | "supabase" | "unconfigured";
  search(query: string, limit?: number): Promise<SearchHit[]>;
  fetch(id: string): Promise<SearchHit | null>;
  listFolders(parentId?: string): Promise<Record<string, unknown>[]>;
  listMaterials(options?: {
    folderId?: string;
    type?: string;
    limit?: number;
  }): Promise<Record<string, unknown>[]>;
  createNote(input: {
    title: string;
    content: string;
    folderId?: string;
  }): Promise<Record<string, unknown>>;
  listFlashcards(topic?: string, limit?: number): Promise<Record<string, unknown>[]>;
  createFlashcard(input: {
    topic: string;
    front: string;
    back: string;
    folderId?: string;
  }): Promise<Record<string, unknown>>;
  listExamGoals(): Promise<Record<string, unknown>[]>;
  getStats(): Promise<Record<string, unknown>>;
  close?(): void;
}

interface SqliteDb {
  prepare(sql: string): {
    all(...params: unknown[]): Record<string, unknown>[];
    get(...params: unknown[]): Record<string, unknown> | undefined;
    run(...params: unknown[]): { changes: number };
  };
  close?(): void;
}

class SqliteVaultBackend implements VaultBackend {
  readonly mode = "sqlite" as const;
  private readonly db: SqliteDb;
  private readonly userId: string;
  private readonly scopeByUser: boolean;
  private readonly tableColumnsCache = new Map<string, Set<string>>();

  constructor(dbPath: string, explicitUserId?: string) {
    const { DatabaseSync } = require("node:sqlite") as {
      DatabaseSync: new (path: string) => SqliteDb;
    };
    this.db = new DatabaseSync(dbPath);
    const trimmed = explicitUserId?.trim();
    this.userId = trimmed || "guest";
    this.scopeByUser = Boolean(trimmed);
  }

  close(): void {
    try {
      this.db.close?.();
    } catch {
      // ignore close errors on shutdown
    }
  }

  private hasTable(name: string): boolean {
    if (!ALLOWED_TABLES.has(name)) return false;
    const row = this.db
      .prepare("SELECT name FROM sqlite_master WHERE type='table' AND name=?")
      .get(name);
    return Boolean(row);
  }

  private hasColumn(table: string, column: string): boolean {
    if (!ALLOWED_TABLES.has(table)) return false;
    let cols = this.tableColumnsCache.get(table);
    if (!cols) {
      const rows = this.db.prepare(`PRAGMA table_info(${table})`).all();
      cols = new Set(rows.map((r) => String(r.name)));
      this.tableColumnsCache.set(table, cols);
    }
    return cols.has(column);
  }

  private userScopeClause(table: string): { sql: string; params: unknown[] } {
    if (this.scopeByUser && this.hasColumn(table, "user_id")) {
      return { sql: "user_id = ?", params: [this.userId] };
    }
    return { sql: "", params: [] };
  }

  async search(query: string, limit = 15): Promise<SearchHit[]> {
    const safeLimit = clampLimit(limit, 15, 50);
    const pattern = `%${escapeLike(query)}%`;
    const hits: SearchHit[] = [];

    if (this.hasTable("materials")) {
      const scope = this.userScopeClause("materials");
      const scopeSql = scope.sql ? ` AND ${scope.sql}` : "";
      const rows = this.db
        .prepare(
          `SELECT id, title, type, description, content, folder_id, created_at
           FROM materials
           WHERE (title LIKE ? ESCAPE '\\' OR description LIKE ? ESCAPE '\\' OR content LIKE ? ESCAPE '\\')${scopeSql}
           LIMIT ?`
        )
        .all(pattern, pattern, pattern, ...scope.params, safeLimit);
      for (const r of rows) {
        const snippet = String(r.content || r.description || "").slice(0, 400);
        hits.push({
          id: `material:${r.id}`,
          title: String(r.title || "Untitled Material"),
          text: snippet,
          url: `studyvault://material/${encodeURIComponent(String(r.id))}`,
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
      const scope = this.userScopeClause("notes");
      const scopeSql = scope.sql ? ` AND ${scope.sql}` : "";
      const rows = this.db
        .prepare(
          `SELECT id, title, content, folder_id, updated_at
           FROM notes
           WHERE (title LIKE ? ESCAPE '\\' OR content LIKE ? ESCAPE '\\')${scopeSql}
           LIMIT ?`
        )
        .all(pattern, pattern, ...scope.params, safeLimit);
      for (const r of rows) {
        hits.push({
          id: `note:${r.id}`,
          title: String(r.title || "Untitled Note"),
          text: String(r.content || "").slice(0, 400),
          url: `studyvault://note/${encodeURIComponent(String(r.id))}`,
          metadata: {
            kind: "note",
            folder_id: r.folder_id,
            updated_at: r.updated_at,
          },
        });
      }
    }

    if (this.hasTable("document_chunks")) {
      const scope = this.userScopeClause("document_chunks");
      const scopeSql = scope.sql ? ` AND ${scope.sql}` : "";
      const rows = this.db
        .prepare(
          `SELECT id, material_id, page_number, chunk_index, text
           FROM document_chunks
           WHERE text LIKE ? ESCAPE '\\'${scopeSql}
           LIMIT ?`
        )
        .all(pattern, ...scope.params, safeLimit);
      for (const r of rows) {
        hits.push({
          id: `chunk:${r.id}`,
          title: `Document Excerpt (Page ${r.page_number ?? 1})`,
          text: String(r.text || "").slice(0, 500),
          url: `studyvault://material/${encodeURIComponent(String(r.material_id))}#page=${r.page_number ?? 1}`,
          metadata: {
            kind: "document_chunk",
            material_id: r.material_id,
            page_number: r.page_number,
            chunk_index: r.chunk_index,
          },
        });
      }
    }

    return hits.slice(0, safeLimit);
  }

  async fetch(id: string): Promise<SearchHit | null> {
    const { prefix, rawId } = parseItemId(id);
    if (!rawId) return null;

    if ((!prefix || prefix === "material") && this.hasTable("materials")) {
      const scope = this.userScopeClause("materials");
      const scopeSql = scope.sql ? ` AND ${scope.sql}` : "";
      const row = this.db
        .prepare(`SELECT * FROM materials WHERE id = ?${scopeSql}`)
        .get(rawId, ...scope.params);
      if (row) {
        let fullText = String(row.content || row.description || "");
        if (!fullText && this.hasTable("document_chunks")) {
          const chunkScope = this.userScopeClause("document_chunks");
          const chunkScopeSql = chunkScope.sql ? ` AND ${chunkScope.sql}` : "";
          const chunks = this.db
            .prepare(
              `SELECT page_number, text FROM document_chunks WHERE material_id = ?${chunkScopeSql} ORDER BY page_number, chunk_index LIMIT 50`
            )
            .all(rawId, ...chunkScope.params);
          fullText = chunks
            .map((c) => `[Page ${c.page_number ?? 1}]\n${c.text}`)
            .join("\n\n");
        }
        return {
          id: `material:${row.id}`,
          title: String(row.title || "Untitled Material"),
          text: fullText || "(No extracted text available)",
          url: `studyvault://material/${encodeURIComponent(String(row.id))}`,
          metadata: { ...row },
        };
      }
    }

    if ((!prefix || prefix === "note") && this.hasTable("notes")) {
      const scope = this.userScopeClause("notes");
      const scopeSql = scope.sql ? ` AND ${scope.sql}` : "";
      const row = this.db
        .prepare(`SELECT * FROM notes WHERE id = ?${scopeSql}`)
        .get(rawId, ...scope.params);
      if (row) {
        return {
          id: `note:${row.id}`,
          title: String(row.title || "Untitled Note"),
          text: String(row.content || ""),
          url: `studyvault://note/${encodeURIComponent(String(row.id))}`,
          metadata: { ...row },
        };
      }
    }

    if ((!prefix || prefix === "chunk") && this.hasTable("document_chunks")) {
      const scope = this.userScopeClause("document_chunks");
      const scopeSql = scope.sql ? ` AND ${scope.sql}` : "";
      const row = this.db
        .prepare(`SELECT * FROM document_chunks WHERE id = ?${scopeSql}`)
        .get(rawId, ...scope.params);
      if (row) {
        const { embedding: _omittedEmbedding, ...safeMetadata } = row;
        return {
          id: `chunk:${row.id}`,
          title: `Document Excerpt (Page ${row.page_number ?? 1})`,
          text: String(row.text || ""),
          url: `studyvault://material/${encodeURIComponent(String(row.material_id))}#page=${row.page_number ?? 1}`,
          metadata: safeMetadata,
        };
      }
    }

    return null;
  }

  async listFolders(parentId?: string): Promise<Record<string, unknown>[]> {
    if (!this.hasTable("folders")) return [];
    const clauses: string[] = [];
    const params: unknown[] = [];
    const scope = this.userScopeClause("folders");
    if (scope.sql) {
      clauses.push(scope.sql);
      params.push(...scope.params);
    }
    if (parentId) {
      clauses.push("parent_id = ?");
      params.push(parentId);
    }
    const where = clauses.length ? `WHERE ${clauses.join(" AND ")}` : "";
    return this.db
      .prepare(`SELECT * FROM folders ${where} ORDER BY name`)
      .all(...params);
  }

  async listMaterials(options?: {
    folderId?: string;
    type?: string;
    limit?: number;
  }): Promise<Record<string, unknown>[]> {
    if (!this.hasTable("materials")) return [];
    const clauses: string[] = [];
    const params: unknown[] = [];
    const scope = this.userScopeClause("materials");
    if (scope.sql) {
      clauses.push(scope.sql);
      params.push(...scope.params);
    }
    if (options?.folderId) {
      clauses.push("folder_id = ?");
      params.push(options.folderId);
    }
    if (options?.type) {
      clauses.push("type = ?");
      params.push(options.type);
    }
    const where = clauses.length ? `WHERE ${clauses.join(" AND ")}` : "";
    const limit = clampLimit(options?.limit, 30, 100);
    params.push(limit);
    return this.db
      .prepare(
        `SELECT id, title, type, folder_id, indexing_status, created_at, updated_at FROM materials ${where} ORDER BY updated_at DESC LIMIT ?`
      )
      .all(...params);
  }

  async createNote(input: {
    title: string;
    content: string;
    folderId?: string;
  }): Promise<Record<string, unknown>> {
    if (!this.hasTable("notes")) {
      throw new Error("SQLite table 'notes' does not exist.");
    }
    const id = randomUUID();
    const now = new Date().toISOString();
    this.db
      .prepare(
        `INSERT INTO notes (id, user_id, folder_id, title, content, created_at, updated_at, sync_status)
         VALUES (?, ?, ?, ?, ?, ?, ?, 'pending')`
      )
      .run(id, this.userId, input.folderId ?? null, input.title, input.content, now, now);
    return { id, title: input.title, folder_id: input.folderId ?? null, created_at: now };
  }

  async listFlashcards(topic?: string, limit = 30): Promise<Record<string, unknown>[]> {
    if (!this.hasTable("flashcards")) return [];
    const safeLimit = clampLimit(limit, 30, 100);
    const clauses: string[] = [];
    const params: unknown[] = [];
    const scope = this.userScopeClause("flashcards");
    if (scope.sql) {
      clauses.push(scope.sql);
      params.push(...scope.params);
    }
    if (topic) {
      clauses.push("topic LIKE ? ESCAPE '\\'");
      params.push(`%${escapeLike(topic)}%`);
    }
    const where = clauses.length ? `WHERE ${clauses.join(" AND ")}` : "";
    params.push(safeLimit);
    return this.db
      .prepare(`SELECT * FROM flashcards ${where} LIMIT ?`)
      .all(...params);
  }

  async createFlashcard(input: {
    topic: string;
    front: string;
    back: string;
    folderId?: string;
  }): Promise<Record<string, unknown>> {
    if (!this.hasTable("flashcards")) {
      throw new Error("SQLite table 'flashcards' does not exist.");
    }
    const id = randomUUID();
    const now = new Date().toISOString();
    this.db
      .prepare(
        `INSERT INTO flashcards (id, user_id, folder_id, topic, front, back, mastery_level, created_at)
         VALUES (?, ?, ?, ?, ?, ?, 0, ?)`
      )
      .run(id, this.userId, input.folderId ?? null, input.topic, input.front, input.back, now);
    return { id, topic: input.topic, front: input.front, back: input.back, created_at: now };
  }

  async listExamGoals(): Promise<Record<string, unknown>[]> {
    if (!this.hasTable("exam_goals")) return [];
    const scope = this.userScopeClause("exam_goals");
    if (scope.sql) {
      return this.db
        .prepare(`SELECT * FROM exam_goals WHERE ${scope.sql}`)
        .all(...scope.params);
    }
    return this.db.prepare("SELECT * FROM exam_goals").all();
  }

  async getStats(): Promise<Record<string, unknown>> {
    const count = (table: string) => {
      if (!this.hasTable(table)) return 0;
      const scope = this.userScopeClause(table);
      const where = scope.sql ? ` WHERE ${scope.sql}` : "";
      return this.db.prepare(`SELECT COUNT(*) AS c FROM ${table}${where}`).get(...scope.params)?.c ?? 0;
    };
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

class SupabaseVaultBackend implements VaultBackend {
  readonly mode = "supabase" as const;
  private readonly client: SupabaseClient;
  private readonly userId?: string;

  constructor(url: string, key: string, userId?: string) {
    this.client = createClient(url, key, {
      global: { fetch: fetchWithTimeout },
    });
    this.userId = userId?.trim() || undefined;
  }

  private logAndThrow(operation: string, error: { message?: string; code?: string }): never {
    console.error(`[study-vault-mcp] Supabase ${operation} failed:`, error.code, error.message);
    throw new Error(`Database error during ${operation}.`);
  }

  async search(query: string, limit = 15): Promise<SearchHit[]> {
    const safeLimit = clampLimit(limit, 15, 50);
    const safeQ = sanitizePostgrestSearchTerm(query);
    if (!safeQ) return [];
    const hits: SearchHit[] = [];

    let matQuery = this.client
      .from("materials")
      .select("id, title, type, description, content, folder_id, created_at")
      .or(`title.ilike.%${safeQ}%,description.ilike.%${safeQ}%,content.ilike.%${safeQ}%`)
      .limit(safeLimit);
    if (this.userId) matQuery = matQuery.eq("user_id", this.userId);
    const { data: materials, error: matErr } = await matQuery;
    if (matErr) this.logAndThrow("search(materials)", matErr);

    for (const r of materials ?? []) {
      hits.push({
        id: `material:${r.id}`,
        title: String(r.title || "Untitled Material"),
        text: String(r.content || r.description || "").slice(0, 400),
        url: `studyvault://material/${encodeURIComponent(String(r.id))}`,
        metadata: { kind: "material", type: r.type, folder_id: r.folder_id },
      });
    }

    let noteQuery = this.client
      .from("notes")
      .select("id, title, content, folder_id, updated_at")
      .or(`title.ilike.%${safeQ}%,content.ilike.%${safeQ}%`)
      .limit(safeLimit);
    if (this.userId) noteQuery = noteQuery.eq("user_id", this.userId);
    const { data: notes, error: noteErr } = await noteQuery;
    if (noteErr) this.logAndThrow("search(notes)", noteErr);

    for (const r of notes ?? []) {
      hits.push({
        id: `note:${r.id}`,
        title: String(r.title || "Untitled Note"),
        text: String(r.content || "").slice(0, 400),
        url: `studyvault://note/${encodeURIComponent(String(r.id))}`,
        metadata: { kind: "note", folder_id: r.folder_id, updated_at: r.updated_at },
      });
    }

    return hits.slice(0, safeLimit);
  }

  async fetch(id: string): Promise<SearchHit | null> {
    const { prefix, rawId } = parseItemId(id);
    if (!rawId) return null;

    if (!prefix || prefix === "material") {
      let q = this.client.from("materials").select("*").eq("id", rawId);
      if (this.userId) q = q.eq("user_id", this.userId);
      const { data, error } = await q.maybeSingle();
      if (error) {
        if (error.code === "22P02") return null;
        this.logAndThrow("fetch(material)", error);
      }
      if (data) {
        return {
          id: `material:${data.id}`,
          title: String(data.title || "Untitled Material"),
          text: String(data.content || data.description || "(No text content)"),
          url: `studyvault://material/${encodeURIComponent(String(data.id))}`,
          metadata: data,
        };
      }
    }

    if (!prefix || prefix === "note") {
      let q = this.client.from("notes").select("*").eq("id", rawId);
      if (this.userId) q = q.eq("user_id", this.userId);
      const { data, error } = await q.maybeSingle();
      if (error) {
        if (error.code === "22P02") return null;
        this.logAndThrow("fetch(note)", error);
      }
      if (data) {
        return {
          id: `note:${data.id}`,
          title: String(data.title || "Untitled Note"),
          text: String(data.content || ""),
          url: `studyvault://note/${encodeURIComponent(String(data.id))}`,
          metadata: data,
        };
      }
    }

    return null;
  }

  async listFolders(parentId?: string): Promise<Record<string, unknown>[]> {
    let q = this.client.from("folders").select("*").order("name");
    if (this.userId) q = q.eq("user_id", this.userId);
    if (parentId) q = q.eq("parent_id", parentId);
    const { data, error } = await q;
    if (error) this.logAndThrow("listFolders", error);
    return data ?? [];
  }

  async listMaterials(options?: {
    folderId?: string;
    type?: string;
    limit?: number;
  }): Promise<Record<string, unknown>[]> {
    let q = this.client
      .from("materials")
      .select("id, title, type, folder_id, indexing_status, created_at, updated_at")
      .order("updated_at", { ascending: false })
      .limit(clampLimit(options?.limit, 30, 100));
    if (this.userId) q = q.eq("user_id", this.userId);
    if (options?.folderId) q = q.eq("folder_id", options.folderId);
    if (options?.type) q = q.eq("type", options.type);
    const { data, error } = await q;
    if (error) this.logAndThrow("listMaterials", error);
    return data ?? [];
  }

  async createNote(input: {
    title: string;
    content: string;
    folderId?: string;
  }): Promise<Record<string, unknown>> {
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
    if (error) this.logAndThrow("createNote", error);
    return data;
  }

  async listFlashcards(topic?: string, limit = 30): Promise<Record<string, unknown>[]> {
    let q = this.client.from("flashcards").select("*").limit(clampLimit(limit, 30, 100));
    if (this.userId) q = q.eq("user_id", this.userId);
    if (topic) q = q.ilike("topic", `%${escapeLike(topic)}%`);
    const { data, error } = await q;
    if (error) this.logAndThrow("listFlashcards", error);
    return data ?? [];
  }

  async createFlashcard(input: {
    topic: string;
    front: string;
    back: string;
    folderId?: string;
  }): Promise<Record<string, unknown>> {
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
    if (error) this.logAndThrow("createFlashcard", error);
    return data;
  }

  async listExamGoals(): Promise<Record<string, unknown>[]> {
    let q = this.client.from("exam_goals").select("*");
    if (this.userId) q = q.eq("user_id", this.userId);
    const { data, error } = await q;
    if (error) this.logAndThrow("listExamGoals", error);
    return data ?? [];
  }

  async getStats(): Promise<Record<string, unknown>> {
    const tables = ["folders", "materials", "notes", "flashcards", "exam_goals"];
    const counts: Record<string, unknown> = { backend: "supabase" };
    for (const t of tables) {
      let q = this.client.from(t).select("*", { count: "exact", head: true });
      if (this.userId) q = q.eq("user_id", this.userId);
      const { count, error } = await q;
      if (error) this.logAndThrow(`getStats(${t})`, error);
      counts[t] = count ?? 0;
    }
    return counts;
  }
}

class UnconfiguredVaultBackend implements VaultBackend {
  readonly mode = "unconfigured" as const;
  private fail(): never {
    throw new Error(
      "Study Vault backend is not configured. Set STUDY_VAULT_DB_PATH (SQLite) or SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY/SUPABASE_ANON_KEY."
    );
  }
  async search(): Promise<SearchHit[]> { return this.fail(); }
  async fetch(): Promise<SearchHit | null> { return this.fail(); }
  async listFolders(): Promise<Record<string, unknown>[]> { return this.fail(); }
  async listMaterials(): Promise<Record<string, unknown>[]> { return this.fail(); }
  async createNote(): Promise<Record<string, unknown>> { return this.fail(); }
  async listFlashcards(): Promise<Record<string, unknown>[]> { return this.fail(); }
  async createFlashcard(): Promise<Record<string, unknown>> { return this.fail(); }
  async listExamGoals(): Promise<Record<string, unknown>[]> { return this.fail(); }
  async getStats(): Promise<Record<string, unknown>> {
    return {
      backend: "unconfigured",
      hint: "Set STUDY_VAULT_DB_PATH or SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY",
    };
  }
}

export function createVaultBackend(): VaultBackend {
  const dbPath = process.env.STUDY_VAULT_DB_PATH?.trim();
  if (dbPath) {
    if (existsSync(dbPath) && statSync(dbPath).isFile()) {
      return new SqliteVaultBackend(dbPath, process.env.STUDY_VAULT_USER_ID);
    }
    console.warn(
      `[study-vault-mcp] WARNING: STUDY_VAULT_DB_PATH does not point to an existing file: "${dbPath}"`
    );
  }

  const supabaseUrl = process.env.SUPABASE_URL?.trim();
  const supabaseKey =
    process.env.SUPABASE_SERVICE_ROLE_KEY?.trim() ||
    process.env.SUPABASE_ANON_KEY?.trim();
  if (supabaseUrl && supabaseKey) {
    return new SupabaseVaultBackend(
      validateSupabaseUrl(supabaseUrl),
      supabaseKey,
      process.env.STUDY_VAULT_USER_ID
    );
  }

  return new UnconfiguredVaultBackend();
}
