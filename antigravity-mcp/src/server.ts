import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import type { AntigravityClient } from "./client.js";

function jsonResult(data: unknown) {
  return {
    content: [{ type: "text" as const, text: JSON.stringify(data, null, 2) }],
  };
}

interface ConversationRecord {
  id: string;
  metadata?: {
    createTime?: string;
    projectId?: string;
    environmentId?: string;
    tags?: string[];
  };
  annotations?: {
    title?: string;
    tags?: string[];
    archived?: boolean;
    pinned?: boolean;
    starred?: boolean;
    conversationGroupId?: string;
  };
  state?: {
    summary?: string;
    runState?: string;
    updateTime?: string;
  };
}

export function createAntigravityMcpServer(client: AntigravityClient): McpServer {
  const server = new McpServer({
    name: "antigravity-mcp",
    version: "1.0.0",
  });

  // ChatGPT Connector standard `search`
  server.tool(
    "search",
    "Search local Antigravity conversations by title, summary, or tags.",
    {
      query: z.string().min(1).max(500).describe("Search query to match conversation title, summary, or tags."),
      limit: z.number().int().min(1).max(50).optional().describe("Max results (default 15)."),
    },
    async ({ query, limit }) => {
      const data = await client.call<{ conversations?: ConversationRecord[] }>(
        "ListConversations",
        { pageSize: 50, includeArchived: true }
      );
      const q = query.toLowerCase();
      const matched = (data.conversations ?? [])
        .filter((c) => {
          const title = (c.annotations?.title ?? "").toLowerCase();
          const summary = (c.state?.summary ?? "").toLowerCase();
          const tags = [
            ...(c.metadata?.tags ?? []),
            ...(c.annotations?.tags ?? []),
          ]
            .join(" ")
            .toLowerCase();
          return (
            title.includes(q) ||
            summary.includes(q) ||
            tags.includes(q) ||
            c.id.toLowerCase().includes(q)
          );
        })
        .slice(0, limit ?? 15)
        .map((c) => ({
          id: c.id,
          title: c.annotations?.title || c.state?.summary || c.id,
          url: `antigravity://conversation/${encodeURIComponent(c.id)}`,
          snippet: c.state?.summary || "",
          metadata: {
            runState: c.state?.runState,
            projectId: c.metadata?.projectId,
            updateTime: c.state?.updateTime,
            pinned: c.annotations?.pinned ?? false,
            starred: c.annotations?.starred ?? false,
            archived: c.annotations?.archived ?? false,
          },
        }));

      return jsonResult({ results: matched });
    }
  );

  // ChatGPT Connector standard `fetch`
  server.tool(
    "fetch",
    "Fetch full metadata, annotations, and run state for an Antigravity conversation by ID.",
    {
      id: z.string().min(1).max(256).describe("Conversation ID."),
    },
    async ({ id }) => {
      const data = await client.call<{ conversation?: ConversationRecord }>(
        "GetConversation",
        { conversationId: id }
      );
      const c = data.conversation ?? (data as unknown as ConversationRecord);
      const resolvedId = c.id ?? id;
      return jsonResult({
        id: resolvedId,
        title: c.annotations?.title || c.state?.summary || id,
        url: `antigravity://conversation/${encodeURIComponent(resolvedId)}`,
        text: JSON.stringify(c, null, 2),
        metadata: c,
      });
    }
  );

  server.tool(
    "list_conversations",
    "List Antigravity conversations ordered by most recently modified.",
    {
      pageSize: z.number().int().min(1).max(100).optional().describe("Max results (default 20)."),
      pageToken: z.string().max(512).optional().describe("Pagination token from a previous call."),
      projectId: z.string().max(256).optional().describe("Filter by project ID."),
      tags: z.array(z.string().max(100)).max(50).optional().describe("Filter by metadata tags."),
      includeArchived: z.boolean().optional().describe("Include archived conversations (default false)."),
    },
    async ({ pageSize, pageToken, projectId, tags, includeArchived }) => {
      const body: Record<string, unknown> = {
        pageSize: pageSize ?? 20,
        includeArchived: includeArchived ?? false,
      };
      if (pageToken) body.pageToken = pageToken;
      if (projectId) body.projectId = projectId;
      if (tags?.length) body.tags = tags;
      return jsonResult(await client.call("ListConversations", body));
    }
  );

  server.tool(
    "get_conversation",
    "Get an Antigravity conversation's metadata, annotations, and current runState.",
    {
      conversationId: z.string().min(1).max(256).describe("Conversation ID."),
    },
    async ({ conversationId }) =>
      jsonResult(await client.call("GetConversation", { conversationId }))
  );

  server.tool(
    "create_conversation",
    "Create a new Antigravity conversation and optionally send an initial prompt to run a task.",
    {
      prompt: z.string().max(100_000).optional().describe("Initial prompt text to start running immediately."),
      title: z.string().max(500).optional().describe("Optional conversation title."),
      model: z
        .enum(["flash_lite", "flash", "pro"])
        .optional()
        .describe("Model tier alias (default 'flash')."),
      projectId: z.string().max(256).optional().describe("Optional project ID (defaults to ANTIGRAVITY_PROJECT_ID)."),
      tags: z.array(z.string().max(100)).max(50).optional().describe("Optional client tags."),
    },
    async ({ prompt, title, model, projectId, tags }) => {
      const body: Record<string, unknown> = {};
      const resolvedProjectId = projectId || client.statusSummary.defaultProjectId;
      if (resolvedProjectId) body.projectId = resolvedProjectId;
      if (title) body.title = title;
      if (model) body.model = model;
      if (tags?.length) body.tags = tags;
      if (prompt && prompt.trim()) body.prompt = [{ text: prompt }];
      return jsonResult(await client.call("CreateConversation", body));
    }
  );

  server.tool(
    "update_conversation",
    "Update title, pinned, starred, archived, tags, or group on an Antigravity conversation.",
    {
      conversationId: z.string().min(1).max(256).describe("Conversation ID to update."),
      title: z.string().max(500).optional().describe("New title."),
      pinned: z.boolean().optional().describe("Pin or unpin conversation."),
      starred: z.boolean().optional().describe("Star or unstar conversation."),
      archived: z.boolean().optional().describe("Archive or unarchive conversation."),
      tags: z.array(z.string().max(100)).max(50).optional().describe("Replace user tags."),
      conversationGroupId: z.string().max(256).optional().describe("Group ID (pass '' to clear)."),
    },
    async ({ conversationId, ...annotations }) => {
      const cleanAnnotations = Object.fromEntries(
        Object.entries(annotations).filter(([, v]) => v !== undefined)
      );
      return jsonResult(
        await client.call("UpdateConversation", {
          conversationId,
          annotations: cleanAnnotations,
        })
      );
    }
  );

  server.tool(
    "delete_conversation",
    "Permanently delete an Antigravity conversation (irreversible).",
    {
      conversationId: z.string().min(1).max(256).describe("Conversation ID to delete."),
    },
    async ({ conversationId }) =>
      jsonResult(await client.call("DeleteConversation", { conversationId }))
  );

  server.tool(
    "antigravity_status",
    "Check Antigravity language server connection status and default project.",
    {},
    async () => jsonResult(client.statusSummary)
  );

  return server;
}
