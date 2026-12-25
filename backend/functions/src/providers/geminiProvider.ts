import { defineSecret } from "firebase-functions/params";
import { readConfig } from "../config.js";
import type { GeneratePathwayOptions, LLMProvider } from "./llmProvider.js";
import { postJson, resolveApiKey } from "./providerUtils.js";

export const geminiApiKey = defineSecret("GEMINI_API_KEY");

const DEFAULT_GEMINI_BASE_URL =
  "https://generativelanguage.googleapis.com/v1beta";

interface GeminiGenerateContentResponse {
  candidates?: Array<{
    finishReason?: string;
    content?: {
      parts?: Array<{ text?: string }>;
    };
  }>;
  promptFeedback?: {
    blockReason?: string;
  };
}

export interface GeminiProviderOptions {
  model?: string;
  apiKey?: string;
  baseUrl?: string;
  fetchFn?: typeof fetch;
  timeoutMs?: number;
  env?: NodeJS.ProcessEnv;
}

/** Gemini 1.5 Flash provider backed by Google Generative Language REST API. */
export class GeminiProvider implements LLMProvider {
  readonly name = "gemini";
  readonly model: string;

  private readonly explicitApiKey?: string;
  private readonly baseUrl: string;
  private readonly fetchFn?: typeof fetch;
  private readonly timeoutMs?: number;
  private readonly env: NodeJS.ProcessEnv;

  constructor(options: GeminiProviderOptions = {}) {
    this.env = options.env ?? process.env;
    const config = readConfig(this.env);
    this.model = options.model?.trim() || config.geminiModel;
    this.explicitApiKey = options.apiKey;
    this.baseUrl = (options.baseUrl?.trim() || DEFAULT_GEMINI_BASE_URL).replace(
      /\/+$/,
      "",
    );
    this.fetchFn = options.fetchFn;
    this.timeoutMs = options.timeoutMs;
  }

  async generatePathway(
    goal: string,
    options: GeneratePathwayOptions = {},
  ): Promise<unknown> {
    const apiKey = resolveApiKey(
      this.explicitApiKey,
      "GEMINI_API_KEY",
      geminiApiKey,
      this.env,
    );

    const requestBody: Record<string, unknown> = {
      contents: [{ role: "user", parts: [{ text: goal }] }],
      generationConfig: {
        temperature: options.temperature ?? 0.2,
        responseMimeType: options.responseMimeType ?? "application/json",
      },
    };

    if (options.systemPrompt?.trim()) {
      requestBody.systemInstruction = {
        parts: [{ text: options.systemPrompt.trim() }],
      };
    }

    const url = `${this.baseUrl}/models/${encodeURIComponent(this.model)}:generateContent`;
    const payload = await postJson<GeminiGenerateContentResponse>({
      url,
      headers: {
        "x-goog-api-key": apiKey,
      },
      body: requestBody,
      providerLabel: "Gemini",
      fetchFn: this.fetchFn,
      timeoutMs: this.timeoutMs,
    });

    const blockReason = payload.promptFeedback?.blockReason;
    if (blockReason) {
      throw new Error(`Gemini blocked prompt (${blockReason})`);
    }

    const text = payload.candidates?.[0]?.content?.parts
      ?.map((part) => part.text ?? "")
      .join("")
      .trim();

    if (!text) {
      throw new Error("Gemini returned an empty response");
    }

    return text;
  }
}
