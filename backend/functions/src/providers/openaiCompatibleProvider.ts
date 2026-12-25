import { defineSecret } from "firebase-functions/params";
import type { GeneratePathwayOptions, LLMProvider } from "./llmProvider.js";
import { postJson, resolveApiKey } from "./providerUtils.js";

export const openaiApiKey = defineSecret("OPENAI_API_KEY");

const DEFAULT_OPENAI_BASE_URL = "https://api.openai.com/v1";
const DEFAULT_OPENAI_MODEL = "gpt-4o-mini";

interface OpenAIChatCompletionResponse {
  choices?: Array<{
    message?: {
      content?: string | null;
    };
  }>;
}

export interface OpenAICompatibleProviderOptions {
  model?: string;
  apiKey?: string;
  baseUrl?: string;
  fetchFn?: typeof fetch;
  timeoutMs?: number;
  env?: NodeJS.ProcessEnv;
}

/**
 * Adapter for OpenAI-compatible `/chat/completions` endpoints.
 * Selected when `LLM_PROVIDER=openai`.
 */
export class OpenAICompatibleProvider implements LLMProvider {
  readonly name = "openai";
  readonly model: string;

  private readonly explicitApiKey?: string;
  private readonly baseUrl: string;
  private readonly fetchFn?: typeof fetch;
  private readonly timeoutMs?: number;
  private readonly env: NodeJS.ProcessEnv;

  constructor(options: OpenAICompatibleProviderOptions = {}) {
    this.env = options.env ?? process.env;
    this.model =
      options.model?.trim() ||
      this.env.OPENAI_MODEL?.trim() ||
      DEFAULT_OPENAI_MODEL;
    this.explicitApiKey = options.apiKey;
    this.baseUrl = (
      options.baseUrl?.trim() ||
      this.env.OPENAI_BASE_URL?.trim() ||
      DEFAULT_OPENAI_BASE_URL
    ).replace(/\/+$/, "");
    this.fetchFn = options.fetchFn;
    this.timeoutMs = options.timeoutMs;
  }

  async generatePathway(
    goal: string,
    options: GeneratePathwayOptions = {},
  ): Promise<unknown> {
    const apiKey = resolveApiKey(
      this.explicitApiKey,
      "OPENAI_API_KEY",
      openaiApiKey,
      this.env,
    );

    const messages: Array<{ role: "system" | "user"; content: string }> = [];
    if (options.systemPrompt?.trim()) {
      messages.push({ role: "system", content: options.systemPrompt.trim() });
    }
    messages.push({ role: "user", content: goal });

    const mimeType = options.responseMimeType ?? "application/json";
    const requestBody: Record<string, unknown> = {
      model: this.model,
      temperature: options.temperature ?? 0.2,
      messages,
      ...(mimeType === "application/json"
        ? { response_format: { type: "json_object" } }
        : {}),
    };

    const payload = await postJson<OpenAIChatCompletionResponse>({
      url: `${this.baseUrl}/chat/completions`,
      headers: {
        Authorization: `Bearer ${apiKey}`,
      },
      body: requestBody,
      providerLabel: "OpenAICompatible",
      fetchFn: this.fetchFn,
      timeoutMs: this.timeoutMs,
    });

    const content = payload.choices?.[0]?.message?.content?.trim();
    if (!content) {
      throw new Error("OpenAICompatible returned an empty response");
    }

    return content;
  }
}
