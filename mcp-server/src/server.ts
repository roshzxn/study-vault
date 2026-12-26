import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import type { VaultBackend } from "./vaultBackend.js";

function jsonResult(data: unknown) {
  return {
    content: [{ type: "text" as const, text: JSON.stringify(data, null, 2) }],
  };
}

export function createStudyVaultMcpServer(backend: VaultBackend): McpServer {
  const server = new McpServer({
    name: "study-vault-mcp",
    version: "1.0.0",
  });

  // ChatGPT Connectors / Deep Research standard `search` tool
  server.tool(
    "search",
    "Search across Study Vault notes, materials, and indexed document excerpts.",
    {
      query: z.string().min(1).max(500).describe("Keywords or topic to search for in Study Vault."),
      limit: z.number().int().min(1).max(50).optional().describe("Max results (default 15)."),
    },
    async ({ query, limit }) => {
      const results = await backend.search(query, limit ?? 15);
      return jsonResult({
        results: results.map((r) => ({
          id: r.id,
          title: r.title,
          url: r.url,
          snippet: r.text,
          metadata: r.metadata,
        })),
      });
    }
  );

  // ChatGPT Connectors / Deep Research standard `fetch` tool
  server.tool(
    "fetch",
    "Fetch the full content of a Study Vault item (material, note, or chunk) by its ID.",
    {
      id: z.string().min(1).max(256).describe("Item ID returned by search (e.g. 'note:<uuid>' or 'material:<uuid>')."),
    },
    async ({ id }) => {
      const item = await backend.fetch(id);
      if (!item) {
        return {
          isError: true,
          content: [{ type: "text" as const, text: `Item not found: ${id}` }],
        };
      }
      return jsonResult(item);
    }
  );

  server.tool(
    "list_folders",
    "List Study Vault folders, optionally filtered by parent folder ID.",
    {
      parentId: z.string().min(1).max(256).optional().describe("Optional parent folder ID."),
    },
    async ({ parentId }) => jsonResult({ folders: await backend.listFolders(parentId) })
  );

  server.tool(
    "list_materials",
    "List Study Vault materials (PDFs, documents, links, scans), optionally filtered by folder or type.",
    {
      folderId: z.string().min(1).max(256).optional().describe("Filter by folder ID."),
      type: z.string().min(1).max(64).optional().describe("Filter by material type (e.g. pdf, note, image)."),
      limit: z.number().int().min(1).max(100).optional().describe("Max items (default 30)."),
    },
    async ({ folderId, type, limit }) =>
      jsonResult({
        materials: await backend.listMaterials({ folderId, type, limit }),
      })
  );

  server.tool(
    "create_note",
    "Create a new Markdown study note inside Study Vault.",
    {
      title: z.string().min(1).max(500).describe("Title of the study note."),
      content: z.string().min(1).max(200_000).describe("Markdown body of the note."),
      folderId: z.string().min(1).max(256).optional().describe("Optional folder ID to place the note in."),
    },
    async ({ title, content, folderId }) =>
      jsonResult({ note: await backend.createNote({ title, content, folderId }) })
  );

  server.tool(
    "list_flashcards",
    "List flashcards in Study Vault, optionally filtered by topic.",
    {
      topic: z.string().min(1).max(200).optional().describe("Filter flashcards by topic."),
      limit: z.number().int().min(1).max(100).optional().describe("Max flashcards (default 30)."),
    },
    async ({ topic, limit }) =>
      jsonResult({ flashcards: await backend.listFlashcards(topic, limit ?? 30) })
  );

  server.tool(
    "create_flashcard",
    "Create a new flashcard in Study Vault for spaced repetition.",
    {
      topic: z.string().min(1).max(200).describe("Topic or subject name."),
      front: z.string().min(1).max(10_000).describe("Question or prompt on the front of the card."),
      back: z.string().min(1).max(20_000).describe("Answer or explanation on the back of the card."),
      folderId: z.string().min(1).max(256).optional().describe("Optional folder ID."),
    },
    async ({ topic, front, back, folderId }) =>
      jsonResult({
        flashcard: await backend.createFlashcard({ topic, front, back, folderId }),
      })
  );

  server.tool(
    "list_exam_goals",
    "List upcoming exam goals and target dates in Study Vault.",
    {},
    async () => jsonResult({ exam_goals: await backend.listExamGoals() })
  );

  server.tool(
    "vault_stats",
    "Get summary counts and active backend status for Study Vault.",
    {},
    async () => jsonResult(await backend.getStats())
  );

  return server;
}
