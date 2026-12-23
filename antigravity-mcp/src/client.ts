export interface AntigravityConfig {
  lsAddress: string;
  csrfToken: string;
  defaultProjectId?: string;
}

const REQUEST_TIMEOUT_MS = 30_000;
const ALLOWED_METHODS = new Set([
  "CreateConversation",
  "ListConversations",
  "GetConversation",
  "UpdateConversation",
  "DeleteConversation",
]);
const LOOPBACK_HOSTS = new Set(["127.0.0.1", "localhost", "::1", "[::1]"]);

function validateLsAddress(lsAddress: string): URL {
  if (!lsAddress || /[\s/@?#\\]/.test(lsAddress)) {
    throw new Error(
      "Invalid ANTIGRAVITY_LS_ADDRESS (expected 'host:port' with no scheme, path, query, or credentials)."
    );
  }
  let parsed: URL;
  try {
    parsed = new URL(`http://${lsAddress}`);
  } catch {
    throw new Error("Invalid ANTIGRAVITY_LS_ADDRESS.");
  }
  if (!parsed.hostname || !parsed.port) {
    throw new Error("ANTIGRAVITY_LS_ADDRESS must include both host and port.");
  }
  const port = Number(parsed.port);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error("ANTIGRAVITY_LS_ADDRESS port must be between 1 and 65535.");
  }
  if (!LOOPBACK_HOSTS.has(parsed.hostname.toLowerCase())) {
    throw new Error(
      `ANTIGRAVITY_LS_ADDRESS must be a loopback address (got "${parsed.hostname}").`
    );
  }
  return parsed;
}

export function loadAntigravityConfig(): AntigravityConfig {
  const lsAddress = process.env.ANTIGRAVITY_LS_ADDRESS?.trim() || "";
  const csrfToken = process.env.ANTIGRAVITY_CSRF_TOKEN?.trim() || "";
  const defaultProjectId = process.env.ANTIGRAVITY_PROJECT_ID?.trim() || undefined;
  return { lsAddress, csrfToken, defaultProjectId };
}

export class AntigravityClient {
  private readonly cfg: AntigravityConfig;

  constructor(cfg = loadAntigravityConfig()) {
    this.cfg = cfg;
  }

  get isConfigured(): boolean {
    return Boolean(this.cfg.lsAddress && this.cfg.csrfToken);
  }

  get statusSummary() {
    return {
      connected: this.isConfigured,
      lsAddress: this.cfg.lsAddress || null,
      csrfConfigured: Boolean(this.cfg.csrfToken),
      defaultProjectId: this.cfg.defaultProjectId || null,
    };
  }

  async call<T = Record<string, unknown>>(
    method:
      | "CreateConversation"
      | "ListConversations"
      | "GetConversation"
      | "UpdateConversation"
      | "DeleteConversation",
    body: Record<string, unknown>
  ): Promise<T> {
    if (!ALLOWED_METHODS.has(method)) {
      throw new Error("Unsupported ConversationService method.");
    }
    if (!this.isConfigured) {
      throw new Error(
        "ANTIGRAVITY_LS_ADDRESS and ANTIGRAVITY_CSRF_TOKEN must be set in the environment."
      );
    }

    const baseUrl = validateLsAddress(this.cfg.lsAddress);
    const url = new URL(`/product.v1.ConversationService/${method}`, baseUrl);
    const res = await fetch(url, {
      method: "POST",
      redirect: "error",
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
      headers: {
        "Content-Type": "application/json",
        "Connect-Protocol-Version": "1",
        "x-antigravity-csrf-token": this.cfg.csrfToken,
      },
      body: JSON.stringify(body),
    });

    const text = await res.text();
    if (!res.ok) {
      const redacted = this.cfg.csrfToken
        ? text.replaceAll(this.cfg.csrfToken, "[REDACTED]")
        : text;
      console.error(
        `[antigravity-mcp] ConversationService.${method} failed (${res.status}):`,
        redacted.slice(0, 1000)
      );
      throw new Error(`ConversationService.${method} failed (HTTP ${res.status}).`);
    }
    if (!text) return {} as T;
    try {
      return JSON.parse(text) as T;
    } catch {
      throw new Error(`ConversationService.${method} returned invalid JSON.`);
    }
  }
}
