import { defineSecret } from "firebase-functions/params";
import {
  DEFAULT_REQUEST_TIMEOUT_MS,
  ProviderError,
  postJson,
  resolveApiKey,
  type SecretValueLike,
} from "./httpUtils.js";
import type { GeneratePathwayOptions, LLMProvider } from "./llmProvider.js";

const DEFAULT_OPENAI_BASE_URL = "https://api.openai.com/v1";
const DEFAULT_OPENAI_MODEL = "gpt-4o-mini";

export const openaiApiKey = defineSecret("OPENAI_API_KEY");

interface OpenAIChatResponse {
  choices?: Array<{
    message?: {
      content?: string | Array<{ type?: string; text?: string }>;
    };
  }>;
}

export interface OpenAICompatibleProviderOptions {
  apiKey?: string;
  model?: string;
  baseUrl?: string;
  timeoutMs?: number;
  env?: NodeJS.ProcessEnv;
  secretParam?: SecretValueLike;
  fetchImpl?: typeof fetch;
}

export class OpenAICompatibleProvider implements LLMProvider {
  readonly name = "openai";

  private readonly apiKey?: string;
  private readonly model: string;
  private readonly baseUrl: string;
  private readonly timeoutMs: number;
  private readonly env: NodeJS.ProcessEnv;
  private readonly secretParam: SecretValueLike;
  private readonly fetchImpl?: typeof fetch;

  constructor(options: OpenAICompatibleProviderOptions = {}) {
    this.env = options.env ?? process.env;
    this.apiKey = options.apiKey;
    this.model =
      options.model?.trim() ||
      this.env.OPENAI_MODEL?.trim() ||
      DEFAULT_OPENAI_MODEL;
    this.baseUrl = (
      options.baseUrl?.trim() ||
      this.env.OPENAI_BASE_URL?.trim() ||
      DEFAULT_OPENAI_BASE_URL
    ).replace(/\/+$/, "");
    this.timeoutMs = options.timeoutMs ?? DEFAULT_REQUEST_TIMEOUT_MS;
    this.secretParam = options.secretParam ?? openaiApiKey;
    this.fetchImpl = options.fetchImpl;
  }

  async generatePathway(
    goal: string,
    options: GeneratePathwayOptions = {},
  ): Promise<string> {
    const key = resolveApiKey(
      this.apiKey,
      this.secretParam,
      this.env,
      "OPENAI_API_KEY",
    );

    const url = `${this.baseUrl}/chat/completions`;
    const messages: Array<{ role: "system" | "user"; content: string }> = [];

    if (options.systemPrompt?.trim()) {
      messages.push({ role: "system", content: options.systemPrompt.trim() });
    }
    messages.push({ role: "user", content: goal });

    const payload: Record<string, unknown> = {
      model: this.model,
      messages,
      temperature: options.temperature ?? 0.2,
    };

    if ((options.responseMimeType ?? "application/json") === "application/json") {
      payload.response_format = { type: "json_object" };
    }
    if (options.maxOutputTokens !== undefined) {
      payload.max_tokens = options.maxOutputTokens;
    }

    const response = await postJson<OpenAIChatResponse>(url, {
      headers: {
        Authorization: `Bearer ${key}`,
      },
      body: payload,
      timeoutMs: this.timeoutMs,
      fetchImpl: this.fetchImpl,
      secretToRedact: key,
      providerLabel: "OpenAICompatibleProvider",
    });

    const content = response.choices?.[0]?.message?.content;
    const text =
      typeof content === "string"
        ? content.trim()
        : Array.isArray(content)
          ? content
              .map((part) => (typeof part.text === "string" ? part.text : ""))
              .join("")
              .trim()
          : "";

    if (!text) {
      throw new ProviderError(
        "empty_response",
        "OpenAI-compatible provider returned an empty roadmap response",
        { retryable: true },
      );
    }

    return text;
  }
}
