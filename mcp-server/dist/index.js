import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { StreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/streamableHttp.js";
import dotenv from "dotenv";
import express from "express";
import { resolve } from "node:path";
import { createStudyVaultMcpServer } from "./server.js";
import { createVaultBackend } from "./vaultBackend.js";
// Load mcp-server/.env first, then fallback to parent Study Vault .env
dotenv.config();
dotenv.config({ path: resolve(process.cwd(), "../.env") });
const backend = createVaultBackend();
async function runStdio() {
    const server = createStudyVaultMcpServer(backend);
    const transport = new StdioServerTransport();
    await server.connect(transport);
    console.error(`[study-vault-mcp] Running on stdio (backend=${backend.mode})`);
}
async function runHttp() {
    const app = express();
    app.use(express.json({ limit: "2mb" }));
    const authToken = process.env.MCP_AUTH_TOKEN?.trim();
    const requireAuth = (req, res, next) => {
        if (!authToken)
            return next();
        const header = req.headers.authorization;
        if (header === `Bearer ${authToken}`)
            return next();
        res.status(401).json({ error: "Unauthorized" });
    };
    app.get("/health", async (_req, res) => {
        const stats = await backend.getStats();
        res.json({ ok: true, service: "study-vault-mcp", ...stats });
    });
    app.post("/mcp", requireAuth, async (req, res) => {
        const server = createStudyVaultMcpServer(backend);
        const transport = new StreamableHTTPServerTransport({
            sessionIdGenerator: undefined,
        });
        res.on("close", () => {
            transport.close().catch(() => { });
            server.close().catch(() => { });
        });
        try {
            await server.connect(transport);
            await transport.handleRequest(req, res, req.body);
        }
        catch (err) {
            console.error("[study-vault-mcp] Request error:", err);
            if (!res.headersSent) {
                res.status(500).json({
                    jsonrpc: "2.0",
                    error: { code: -32603, message: "Internal server error" },
                    id: null,
                });
            }
        }
    });
    app.get("/mcp", requireAuth, (_req, res) => {
        res.status(405).json({
            jsonrpc: "2.0",
            error: { code: -32000, message: "Method not allowed (stateless MCP endpoint)" },
            id: null,
        });
    });
    const port = Number(process.env.MCP_PORT || 3333);
    const host = process.env.MCP_HOST || "127.0.0.1";
    app.listen(port, host, () => {
        console.log(`[study-vault-mcp] Streamable HTTP listening at http://${host}:${port}/mcp (backend=${backend.mode}, auth=${authToken ? "bearer" : "none"})`);
    });
}
if (process.argv.includes("--stdio")) {
    runStdio().catch((err) => {
        console.error("[study-vault-mcp] Fatal stdio error:", err);
        process.exit(1);
    });
}
else {
    runHttp().catch((err) => {
        console.error("[study-vault-mcp] Fatal HTTP error:", err);
        process.exit(1);
    });
}
