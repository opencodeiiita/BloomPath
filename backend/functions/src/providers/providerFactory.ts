import { readConfig } from "../config.js";
import { GeminiProvider } from "./geminiProvider.js";
import type { LLMProvider } from "./llmProvider.js";
import { OpenAICompatibleProvider } from "./openaiCompatibleProvider.js";

export type SupportedProviderName = "gemini" | "openai";

export interface ProviderFactoryOptions {
  env?: NodeJS.ProcessEnv;
  apiKey?: string;
  model?: string;
  baseUrl?: string;
  fetchFn?: typeof fetch;
  timeoutMs?: number;
}

/**
 * Instantiates the configured [LLMProvider] from `readConfig().provider`.
 */
export function createLLMProvider(
  options: ProviderFactoryOptions = {},
): LLMProvider {
  const env = options.env ?? process.env;
  const config = readConfig(env);
  const selected = config.provider.trim().toLowerCase();

  switch (selected) {
    case "gemini":
      return new GeminiProvider({
        model: options.model ?? config.geminiModel,
        apiKey: options.apiKey,
        baseUrl: options.baseUrl,
        fetchFn: options.fetchFn,
        timeoutMs: options.timeoutMs,
        env,
      });
    case "openai":
      return new OpenAICompatibleProvider({
        model: options.model,
        apiKey: options.apiKey,
        baseUrl: options.baseUrl,
        fetchFn: options.fetchFn,
        timeoutMs: options.timeoutMs,
        env,
      });
    default:
      throw new Error(
        `Unsupported LLM provider "${config.provider}". Expected "gemini" or "openai".`,
      );
  }
}
