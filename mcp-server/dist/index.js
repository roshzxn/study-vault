import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { StreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/streamableHttp.js";
import { createHash, timingSafeEqual } from "node:crypto";
import dotenv from "dotenv";
import express from "express";
import { resolve } from "node:path";
import { createStudyVaultMcpServer } from "./server.js";
import { createVaultBackend } from "./vaultBackend.js";
// Load mcp-server/.env first, then fallback to parent Study Vault .env
dotenv.config();
dotenv.config({ path: resolve(process.cwd(), "../.env") });
const LOOPBACK_HOSTS = new Set(["127.0.0.1", "localhost", "::1", "[::1]"]);
function isLoopbackHost(host) {
    return LOOPBACK_HOSTS.has(host.trim().toLowerCase());
}
function verifyBearerToken(authHeader, expectedToken) {
    if (!authHeader)
        return false;
    const match = /^Bearer\s+(\S+)$/i.exec(authHeader.trim());
    if (!match)
        return false;
    const actualDigest = createHash("sha256").update(match[1], "utf8").digest();
    const expectedDigest = createHash("sha256").update(expectedToken, "utf8").digest();
    return timingSafeEqual(actualDigest, expectedDigest);
}
function parsePort(raw, fallback) {
    if (!raw?.trim())
        return fallback;
    const port = Number(raw.trim());
    if (!Number.isInteger(port) || port < 1 || port > 65535) {
        throw new Error(`Invalid MCP_PORT: "${raw}" (expected integer 1-65535)`);
    }
    return port;
}
const backend = createVaultBackend();
async function runStdio() {
    const server = createStudyVaultMcpServer(backend);
    const transport = new StdioServerTransport();
    await server.connect(transport);
    const shutdown = () => {
        transport.close().catch(() => { });
        server.close().catch(() => { });
        backend.close?.();
        process.exit(0);
    };
    process.on("SIGINT", shutdown);
    process.on("SIGTERM", shutdown);
    console.error(`[study-vault-mcp] Running on stdio (backend=${backend.mode})`);
}
async function runHttp() {
    const port = parsePort(process.env.MCP_PORT, 3333);
    const host = (process.env.MCP_HOST || "127.0.0.1").trim();
    const authToken = process.env.MCP_AUTH_TOKEN?.trim() || undefined;
    if (!authToken && !isLoopbackHost(host)) {
        console.error(`[study-vault-mcp] Refusing to start on non-loopback host "${host}" without MCP_AUTH_TOKEN set. ` +
            `Generate a strong token (e.g. "openssl rand -hex 32") and set MCP_AUTH_TOKEN, or bind MCP_HOST to 127.0.0.1.`);
        process.exit(1);
    }
    if (!authToken) {
        console.warn(`[study-vault-mcp] WARNING: MCP_AUTH_TOKEN is not set. Requests to http://${host}:${port}/mcp are unauthenticated. ` +
            `Do NOT expose this server via a tunnel (Cloudflare/ngrok) without setting MCP_AUTH_TOKEN.`);
    }
    const app = express();
    app.disable("x-powered-by");
    app.use(express.json({ limit: "1mb" }));
    const requireAuth = (req, res, next) => {
        if (!authToken)
            return next();
        if (verifyBearerToken(req.headers.authorization, authToken))
            return next();
        res.setHeader("WWW-Authenticate", 'Bearer realm="study-vault-mcp"');
        res.status(401).json({ error: "Unauthorized" });
    };
    app.get("/health", async (req, res) => {
        const isAuthenticated = Boolean(authToken && verifyBearerToken(req.headers.authorization, authToken));
        if (!isAuthenticated) {
            res.json({ ok: true, service: "study-vault-mcp" });
            return;
        }
        try {
            const stats = await backend.getStats();
            res.json({ ok: true, service: "study-vault-mcp", ...stats });
        }
        catch (err) {
            console.error("[study-vault-mcp] Health check error:", err);
            res.status(503).json({
                ok: false,
                service: "study-vault-mcp",
                error: "Backend unavailable",
            });
        }
    });
    app.post("/mcp", requireAuth, async (req, res) => {
        const server = createStudyVaultMcpServer(backend);
        const transport = new StreamableHTTPServerTransport({
            sessionIdGenerator: undefined,
        });
        let closed = false;
        const cleanup = () => {
            if (closed)
                return;
            closed = true;
            transport.close().catch(() => { });
            server.close().catch(() => { });
        };
        res.on("close", cleanup);
        try {
            await server.connect(transport);
            await transport.handleRequest(req, res, req.body);
        }
        catch (err) {
            console.error("[study-vault-mcp] Request error:", err);
            cleanup();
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
    app.delete("/mcp", requireAuth, (_req, res) => {
        res.status(405).json({
            jsonrpc: "2.0",
            error: { code: -32000, message: "Method not allowed (stateless MCP endpoint)" },
            id: null,
        });
    });
    app.use((err, _req, res, _next) => {
        const errType = typeof err === "object" && err !== null && "type" in err
            ? String(err.type)
            : "";
        if (errType === "entity.parse.failed") {
            res.status(400).json({
                jsonrpc: "2.0",
                error: { code: -32700, message: "Invalid JSON payload" },
                id: null,
            });
            return;
        }
        if (errType === "entity.too.large") {
            res.status(413).json({
                jsonrpc: "2.0",
                error: { code: -32000, message: "Request payload too large" },
                id: null,
            });
            return;
        }
        console.error("[study-vault-mcp] Unhandled HTTP error:", err);
        if (!res.headersSent) {
            res.status(500).json({
                jsonrpc: "2.0",
                error: { code: -32603, message: "Internal server error" },
                id: null,
            });
        }
    });
    const httpServer = app.listen(port, host, () => {
        console.log(`[study-vault-mcp] Streamable HTTP listening at http://${host}:${port}/mcp (backend=${backend.mode}, auth=${authToken ? "bearer" : "none"})`);
    });
    httpServer.on("error", (err) => {
        console.error("[study-vault-mcp] HTTP server error:", err);
        backend.close?.();
        process.exit(1);
    });
    const shutdown = () => {
        httpServer.close(() => {
            backend.close?.();
            process.exit(0);
        });
        setTimeout(() => process.exit(1), 5000).unref();
    };
    process.on("SIGINT", shutdown);
    process.on("SIGTERM", shutdown);
}
if (process.argv.includes("--stdio")) {
    runStdio().catch((err) => {
        console.error("[study-vault-mcp] Fatal stdio error:", err);
        backend.close?.();
        process.exit(1);
    });
}
else {
    runHttp().catch((err) => {
        console.error("[study-vault-mcp] Fatal HTTP error:", err);
        backend.close?.();
        process.exit(1);
    });
}
