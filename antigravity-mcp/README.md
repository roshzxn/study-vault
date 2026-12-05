# Antigravity Control MCP Server

Controls local **Antigravity** (`ConversationService`) over MCP (Streamable HTTP for ChatGPT & `stdio` for local clients).

## Tools
- `create_conversation` — Start a new Antigravity conversation with an optional prompt, title, and model (`flash_lite`, `flash`, `pro`)
- `list_conversations` — List conversations with filtering (`projectId`, `tags`, `includeArchived`)
- `get_conversation` — Inspect conversation metadata, annotations, and `runState` (`RUN_STATE_IDLE` / `RUN_STATE_RUNNING` / `RUN_STATE_CANCELLING`)
- `update_conversation` — Rename, pin, star, archive, tag, or group conversations
- `delete_conversation` — Permanently delete a conversation
- `search` / `fetch` — ChatGPT Connector-compatible search & fetch across conversations
- `antigravity_status` — Check connection to `ANTIGRAVITY_LS_ADDRESS`

## Setup & Start
Run from inside an Antigravity terminal (so `ANTIGRAVITY_LS_ADDRESS` and `ANTIGRAVITY_CSRF_TOKEN` are already set in your environment):
```bash
cd antigravity-mcp
npm install
npm run build
npm start
```
It listens on `http://127.0.0.1:3334/mcp` (separate from `mcp-server` on port `3333`).

## Connect to ChatGPT
1. Expose port `3334` over HTTPS:
   ```bash
   cloudflared tunnel --url http://127.0.0.1:3334
   ```
2. In **ChatGPT → Settings → Connectors → Advanced → Developer Mode → Create Connector**:
   - **MCP Server URL:** `https://<your-tunnel-url>/mcp`
   - **Authentication:** None (or Bearer token if `MCP_AUTH_TOKEN` is set)
