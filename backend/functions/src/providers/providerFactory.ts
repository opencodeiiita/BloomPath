import { readConfig } from "../config.js";
import {
  GeminiProvider,
  type GeminiProviderOptions,
} from "./geminiProvider.js";
import { ProviderError } from "./httpUtils.js";
import type { LLMProvider } from "./llmProvider.js";
import {
  OpenAICompatibleProvider,
  type OpenAICompatibleProviderOptions,
} from "./openaiCompatibleProvider.js";

export interface CreateProviderOptions {
  env?: NodeJS.ProcessEnv;
  fetchImpl?: typeof fetch;
  timeoutMs?: number;
  geminiOptions?: Omit<GeminiProviderOptions, "env" | "fetchImpl" | "timeoutMs">;
  openaiOptions?: Omit<
    OpenAICompatibleProviderOptions,
    "env" | "fetchImpl" | "timeoutMs"
  >;
}

export function createLLMProvider(
  options: CreateProviderOptions = {},
): LLMProvider {
  const env = options.env ?? process.env;
  const { provider } = readConfig(env);
  const normalized = provider.trim().toLowerCase();

  switch (normalized) {
    case "gemini":
      return new GeminiProvider({
        ...options.geminiOptions,
        env,
        fetchImpl: options.fetchImpl,
        timeoutMs: options.timeoutMs,
      });
    case "openai":
    case "openai-compatible":
      return new OpenAICompatibleProvider({
        ...options.openaiOptions,
        env,
        fetchImpl: options.fetchImpl,
        timeoutMs: options.timeoutMs,
      });
    default:
      throw new ProviderError(
        "config",
        `Unsupported LLM_PROVIDER "${provider}". Supported providers: gemini, openai`,
      );
  }
}
