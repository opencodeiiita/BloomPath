export const DEFAULT_REQUEST_TIMEOUT_MS = 25_000;

export type ProviderErrorKind =
  | "config"
  | "rate_limit"
  | "timeout"
  | "upstream"
  | "blocked"
  | "empty_response";

export class ProviderError extends Error {
  readonly kind: ProviderErrorKind;
  readonly statusCode?: number;
  readonly retryable: boolean;

  constructor(
    kind: ProviderErrorKind,
    message: string,
    options?: { statusCode?: number; retryable?: boolean; cause?: unknown },
  ) {
    super(message, options?.cause ? { cause: options.cause } : undefined);
    this.name = "ProviderError";
    this.kind = kind;
    this.statusCode = options?.statusCode;
    this.retryable = options?.retryable ?? false;
  }
}

export interface SecretValueLike {
  value(): string;
}

export function redactSecret(text: string, secret?: string): string {
  let sanitized = text.replace(/([?&]key=)[^&\s]+/gi, "$1[REDACTED]");
  if (secret && secret.trim().length > 0) {
    sanitized = sanitized.split(secret.trim()).join("[REDACTED]");
  }
  return sanitized;
}

export function resolveApiKey(
  explicitKey: string | undefined,
  secretParam: SecretValueLike | undefined,
  env: NodeJS.ProcessEnv,
  envKeyName: string,
): string {
  const fromExplicit = explicitKey?.trim();
  if (fromExplicit) {
    return fromExplicit;
  }

  if (secretParam) {
    try {
      const fromSecret = secretParam.value()?.trim();
      if (fromSecret) {
        return fromSecret;
      }
    } catch {
      // Secret bindings are unavailable in local unit tests; fall back to env.
    }
  }

  const fromEnv = env[envKeyName]?.trim();
  if (fromEnv) {
    return fromEnv;
  }

  throw new ProviderError(
    "config",
    `Missing required API key (${envKeyName}) for LLM provider`,
  );
}

export interface PostJsonOptions {
  headers: Record<string, string>;
  body: unknown;
  timeoutMs?: number;
  fetchImpl?: typeof fetch;
  secretToRedact?: string;
  providerLabel: string;
}

export async function postJson<TResponse>(
  url: string,
  options: PostJsonOptions,
): Promise<TResponse> {
  const fetchFn = options.fetchImpl ?? globalThis.fetch;
  if (typeof fetchFn !== "function") {
    throw new ProviderError(
      "config",
      `${options.providerLabel} requires a fetch implementation`,
    );
  }

  const timeoutMs = options.timeoutMs ?? DEFAULT_REQUEST_TIMEOUT_MS;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const response = await fetchFn(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...options.headers,
      },
      body: JSON.stringify(options.body),
      signal: controller.signal,
    });

    const rawText = await response.text();
    if (!response.ok) {
      const snippet = redactSecret(
        rawText.slice(0, 200).replace(/\s+/g, " ").trim(),
        options.secretToRedact,
      );
      if (response.status === 429) {
        throw new ProviderError(
          "rate_limit",
          `${options.providerLabel} rate limit exceeded (HTTP 429)${snippet ? `: ${snippet}` : ""}`,
          { statusCode: 429, retryable: true },
        );
      }
      if (response.status === 401 || response.status === 403) {
        throw new ProviderError(
          "config",
          `${options.providerLabel} rejected credentials (HTTP ${response.status})`,
          { statusCode: response.status, retryable: false },
        );
      }
      throw new ProviderError(
        "upstream",
        `${options.providerLabel} request failed (HTTP ${response.status})${snippet ? `: ${snippet}` : ""}`,
        { statusCode: response.status, retryable: response.status >= 500 },
      );
    }

    try {
      return JSON.parse(rawText) as TResponse;
    } catch (error) {
      throw new ProviderError(
        "upstream",
        `${options.providerLabel} returned non-JSON HTTP payload`,
        { retryable: true, cause: error },
      );
    }
  } catch (error) {
    if (error instanceof ProviderError) {
      throw error;
    }
    if (error instanceof Error && error.name === "AbortError") {
      throw new ProviderError(
        "timeout",
        `${options.providerLabel} request timed out after ${timeoutMs}ms`,
        { retryable: true, cause: error },
      );
    }
    const detail =
      error instanceof Error
        ? redactSecret(error.message, options.secretToRedact)
        : "unknown network error";
    throw new ProviderError(
      "upstream",
      `${options.providerLabel} network error: ${detail}`,
      { retryable: true, cause: error },
    );
  } finally {
    clearTimeout(timer);
  }
}
