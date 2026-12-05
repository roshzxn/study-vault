import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { StreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/streamableHttp.js";
import dotenv from "dotenv";
import express from "express";
import { AntigravityClient } from "./client.js";
import { createAntigravityMcpServer } from "./server.js";
dotenv.config();
const client = new AntigravityClient();
async function runStdio() {
    const server = createAntigravityMcpServer(client);
    const transport = new StdioServerTransport();
    await server.connect(transport);
    console.error(`[antigravity-mcp] Running on stdio (connected=${client.isConfigured}, ls=${client.statusSummary.lsAddress})`);
}
async function runHttp() {
    const app = express();
    app.use(express.json({ limit: "2mb" }));
    const authToken = process.env.MCP_AUTH_TOKEN?.trim();
    const requireAuth = (req, res, next) => {
        if (!authToken)
            return next();
        if (req.headers.authorization === `Bearer ${authToken}`)
            return next();
        res.status(401).json({ error: "Unauthorized" });
    };
    app.get("/health", (_req, res) => {
        res.json({ ok: true, service: "antigravity-mcp", ...client.statusSummary });
    });
    app.post("/mcp", requireAuth, async (req, res) => {
        const server = createAntigravityMcpServer(client);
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
            console.error("[antigravity-mcp] Request error:", err);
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
    const port = Number(process.env.MCP_PORT || 3334);
    const host = process.env.MCP_HOST || "127.0.0.1";
    app.listen(port, host, () => {
        console.log(`[antigravity-mcp] Streamable HTTP listening at http://${host}:${port}/mcp (connected=${client.isConfigured}, ls=${client.statusSummary.lsAddress}, auth=${authToken ? "bearer" : "none"})`);
    });
}
if (process.argv.includes("--stdio")) {
    runStdio().catch((err) => {
        console.error("[antigravity-mcp] Fatal stdio error:", err);
        process.exit(1);
    });
}
else {
    runHttp().catch((err) => {
        console.error("[antigravity-mcp] Fatal HTTP error:", err);
        process.exit(1);
    });
}
