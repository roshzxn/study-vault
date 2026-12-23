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

## Security Setup (Required for Tunnels & Non-Loopback Hosts)
Because this server can **create/run prompts** and **permanently delete** local Antigravity conversations, always protect it with a strong `MCP_AUTH_TOKEN` before exposing it via a tunnel or non-loopback interface:
```bash
export MCP_AUTH_TOKEN="$(openssl rand -hex 32)"
# or save it in antigravity-mcp/.env
```
- HTTP mode refuses to start (fails closed) if `MCP_HOST` is not loopback (`127.0.0.1`, `localhost`, `::1`) and `MCP_AUTH_TOKEN` is unset.
- When running on loopback without `MCP_AUTH_TOKEN`, a startup warning is printed.
- `/mcp` uses a constant-time SHA-256 `timingSafeEqual` Bearer token check.
- Unauthenticated `GET /health` returns only `{ "ok": true, "service": "antigravity-mcp" }`; Language Server connection details are returned only when authenticated with `Authorization: Bearer <MCP_AUTH_TOKEN>`.
- `ANTIGRAVITY_LS_ADDRESS` is validated to be a loopback `host:port` with redirects disabled so `ANTIGRAVITY_CSRF_TOKEN` cannot be leaked to remote hosts.

## Connect to ChatGPT
1. Set `MCP_AUTH_TOKEN` (above) and start the server (`npm start`).
2. Expose port `3334` over HTTPS:
   ```bash
   cloudflared tunnel --url http://127.0.0.1:3334
   ```
3. In **ChatGPT → Settings → Connectors → Advanced → Developer Mode → Create Connector**:
   - **MCP Server URL:** `https://<your-tunnel-url>/mcp`
   - **Authentication:** Bearer token set to your `MCP_AUTH_TOKEN`

## Local stdio Mode (Optional)
```bash
npm run start:stdio
```
