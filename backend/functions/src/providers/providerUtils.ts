const DEFAULT_TIMEOUT_MS = 30_000;

export interface SecretLike {
  value(): string;
}

/**
 * Resolves an API key from an explicit override, Firebase secret, or env var.
 * Never embeds the secret value in thrown errors.
 */
export function resolveApiKey(
  explicitKey: string | undefined,
  envVarName: string,
  secret?: SecretLike,
  env: NodeJS.ProcessEnv = process.env,
): string {
  const fromOverride = explicitKey?.trim();
  if (fromOverride) return fromOverride;

  if (secret) {
    try {
      const fromSecret = secret.value()?.trim();
      if (fromSecret) return fromSecret;
    } catch {
      // Outside Cloud Functions runtime, fall back to process.env.
    }
  }

  const fromEnv = env[envVarName]?.trim();
  if (fromEnv) return fromEnv;

  throw new Error(`${envVarName} is not configured`);
}

export interface JsonRequestOptions {
  url: string;
  headers: Record<string, string>;
  body: unknown;
  providerLabel: string;
  fetchFn?: typeof fetch;
  timeoutMs?: number;
}

/** Sends a JSON POST request with timeout protection and safe error reporting. */
export async function postJson<TResponse>({
  url,
  headers,
  body,
  providerLabel,
  fetchFn = globalThis.fetch,
  timeoutMs = DEFAULT_TIMEOUT_MS,
}: JsonRequestOptions): Promise<TResponse> {
  if (typeof fetchFn !== "function") {
    throw new Error(`Fetch API is unavailable for ${providerLabel}`);
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  let response: Response;
  try {
    response = await fetchFn(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...headers,
      },
      body: JSON.stringify(body),
      signal: controller.signal,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    throw new Error(`${providerLabel} request failed: ${message}`, {
      cause: error,
    });
  } finally {
    clearTimeout(timer);
  }

  const rawText = await response.text();
  if (!response.ok) {
    const preview = rawText.replace(/\s+/g, " ").trim().slice(0, 200);
    throw new Error(
      `${providerLabel} API returned HTTP ${response.status}${preview ? `: ${preview}` : ""}`,
    );
  }

  try {
    return JSON.parse(rawText) as TResponse;
  } catch (error) {
    throw new Error(`${providerLabel} returned invalid JSON envelope`, {
      cause: error,
    });
  }
}
