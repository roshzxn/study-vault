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

## 2. Connect to ChatGPT
ChatGPT requires an **HTTPS** Streamable HTTP MCP URL:
1. Start the server: `npm start` (listens on `http://127.0.0.1:3333/mcp`).
2. Expose it over HTTPS with a tunnel (e.g. Cloudflare Tunnel or ngrok):
   ```bash
   cloudflared tunnel --url http://127.0.0.1:3333
   # or: ngrok http 3333
   ```
3. Copy the HTTPS URL and append `/mcp` (e.g. `https://xxxx.trycloudflare.com/mcp`).
4. In **ChatGPT**: go to **Settings → Connectors → Advanced → Developer Mode** (enable it), then **Create Connector**:
   - **MCP Server URL:** `https://<your-tunnel>/mcp`
   - **Authentication:** None (or Bearer token if `MCP_AUTH_TOKEN` is set in `.env`)

## 3. Local stdio Mode (Optional)
```bash
npm run start:stdio
```
