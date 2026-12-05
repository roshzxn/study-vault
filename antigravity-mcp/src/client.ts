export interface AntigravityConfig {
  lsAddress: string;
  csrfToken: string;
  defaultProjectId?: string;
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
    if (!this.isConfigured) {
      throw new Error(
        "ANTIGRAVITY_LS_ADDRESS and ANTIGRAVITY_CSRF_TOKEN must be set in the environment."
      );
    }

    const url = `http://${this.cfg.lsAddress}/product.v1.ConversationService/${method}`;
    const res = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Connect-Protocol-Version": "1",
        "x-antigravity-csrf-token": this.cfg.csrfToken,
      },
      body: JSON.stringify(body),
    });

    const text = await res.text();
    if (!res.ok) {
      throw new Error(`ConversationService.${method} failed (${res.status}): ${text}`);
    }
    return (text ? JSON.parse(text) : {}) as T;
  }
}
