import { defineSecret } from "firebase-functions/params";
import { readConfig } from "../config.js";
import {
  DEFAULT_REQUEST_TIMEOUT_MS,
  ProviderError,
  postJson,
  resolveApiKey,
  type SecretValueLike,
} from "./httpUtils.js";
import type { GeneratePathwayOptions, LLMProvider } from "./llmProvider.js";

const DEFAULT_GEMINI_BASE_URL =
  "https://generativelanguage.googleapis.com/v1beta";

export const geminiApiKey = defineSecret("GEMINI_API_KEY");

interface GeminiPart {
  text?: string;
}

interface GeminiResponse {
  candidates?: Array<{
    content?: {
      parts?: GeminiPart[];
    };
    finishReason?: string;
  }>;
  promptFeedback?: {
    blockReason?: string;
  };
}

export interface GeminiProviderOptions {
  apiKey?: string;
  model?: string;
  baseUrl?: string;
  timeoutMs?: number;
  env?: NodeJS.ProcessEnv;
  secretParam?: SecretValueLike;
  fetchImpl?: typeof fetch;
}

export class GeminiProvider implements LLMProvider {
  readonly name = "gemini";

  private readonly apiKey?: string;
  private readonly model: string;
  private readonly baseUrl: string;
  private readonly timeoutMs: number;
  private readonly env: NodeJS.ProcessEnv;
  private readonly secretParam: SecretValueLike;
  private readonly fetchImpl?: typeof fetch;

  constructor(options: GeminiProviderOptions = {}) {
    this.env = options.env ?? process.env;
    const config = readConfig(this.env);
    this.apiKey = options.apiKey;
    this.model = options.model?.trim() || config.geminiModel;
    this.baseUrl = (options.baseUrl?.trim() || DEFAULT_GEMINI_BASE_URL).replace(
      /\/+$/,
      "",
    );
    this.timeoutMs = options.timeoutMs ?? DEFAULT_REQUEST_TIMEOUT_MS;
    this.secretParam = options.secretParam ?? geminiApiKey;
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
      "GEMINI_API_KEY",
    );

    const url = `${this.baseUrl}/models/${encodeURIComponent(this.model)}:generateContent`;

    const generationConfig: Record<string, unknown> = {
      temperature: options.temperature ?? 0.2,
      responseMimeType: options.responseMimeType ?? "application/json",
    };
    if (options.maxOutputTokens !== undefined) {
      generationConfig.maxOutputTokens = options.maxOutputTokens;
    }

    const payload: Record<string, unknown> = {
      contents: [
        {
          role: "user",
          parts: [{ text: goal }],
        },
      ],
      generationConfig,
    };

    if (options.systemPrompt?.trim()) {
      payload.systemInstruction = {
        parts: [{ text: options.systemPrompt.trim() }],
      };
    }

    const response = await postJson<GeminiResponse>(url, {
      headers: {
        "x-goog-api-key": key,
      },
      body: payload,
      timeoutMs: this.timeoutMs,
      fetchImpl: this.fetchImpl,
      secretToRedact: key,
      providerLabel: "GeminiProvider",
    });

    const blockReason = response.promptFeedback?.blockReason;
    if (blockReason) {
      throw new ProviderError(
        "blocked",
        `Gemini blocked the request (${blockReason})`,
        { retryable: false },
      );
    }

    const text = (response.candidates?.[0]?.content?.parts ?? [])
      .map((part) => (typeof part.text === "string" ? part.text : ""))
      .join("")
      .trim();

    if (!text) {
      throw new ProviderError(
        "empty_response",
        "Gemini returned an empty roadmap response",
        { retryable: true },
      );
    }

    return text;
  }
}
