# Study Vault MCP Server (for ChatGPT & Local MCP Clients)

Exposes Study Vault notes, materials, folders, indexed document chunks, flashcards, and exam goals over the **Model Context Protocol (MCP)**.

## Tools Exposed
- `search` — ChatGPT-compatible search across notes, materials, and `document_chunks`
- `fetch` — ChatGPT-compatible full item retrieval by ID (`note:<id>`, `material:<id>`, `chunk:<id>`)
- `list_folders`, `list_materials`
- `create_note`, `list_flashcards`, `create_flashcard`
- `list_exam_goals`, `vault_stats`

## 1. Build & Start
```bash
cd mcp-server
npm install
npm run build
npm start
```
By default it loads `mcp-server/.env` and falls back to `../.env` (`SUPABASE_URL` / `SUPABASE_ANON_KEY`).  
To use a local SQLite database instead, set `STUDY_VAULT_DB_PATH=/path/to/study_vault_local.db`.

Set `STUDY_VAULT_USER_ID=<your-user-id>` to scope reads and writes to a single user (strongly recommended when using `SUPABASE_SERVICE_ROLE_KEY`).

## 2. Security Setup (Required for Tunnels & Non-Loopback Hosts)
HTTP mode refuses to start (fails closed) if `MCP_HOST` is not a loopback address (`127.0.0.1`, `localhost`, `::1`) and `MCP_AUTH_TOKEN` is unset. When running on loopback without `MCP_AUTH_TOKEN`, a startup warning is printed.

Always set a strong `MCP_AUTH_TOKEN` before exposing the server via Cloudflare Tunnel, ngrok, or any reverse proxy:
```bash
# Generate a 256-bit random token and add it to mcp-server/.env
echo "MCP_AUTH_TOKEN=$(openssl rand -hex 32)" >> .env
```
- All `/mcp` requests are verified with a constant-time SHA-256 `timingSafeEqual` Bearer token check.
- Unauthenticated `GET /health` returns only `{ "ok": true, "service": "study-vault-mcp" }`. Send `Authorization: Bearer <MCP_AUTH_TOKEN>` to include backend database statistics.
- Never commit `.env` files or expose `SUPABASE_SERVICE_ROLE_KEY` to untrusted clients.

## 3. Connect to ChatGPT
ChatGPT requires an **HTTPS** Streamable HTTP MCP URL:
1. Configure `MCP_AUTH_TOKEN` in `mcp-server/.env` and start the server: `npm start` (listens on `http://127.0.0.1:3333/mcp`).
2. Expose it over HTTPS with a tunnel (e.g. Cloudflare Tunnel or ngrok):
   ```bash
   cloudflared tunnel --url http://127.0.0.1:3333
   # or: ngrok http 3333
   ```
3. Copy the HTTPS URL and append `/mcp` (e.g. `https://xxxx.trycloudflare.com/mcp`).
4. In **ChatGPT**: go to **Settings → Connectors → Advanced → Developer Mode** (enable it), then **Create Connector**:
   - **MCP Server URL:** `https://<your-tunnel>/mcp`
   - **Authentication:** Bearer token set to your `MCP_AUTH_TOKEN`

## 4. Local stdio Mode (Optional)
```bash
npm run start:stdio
```
