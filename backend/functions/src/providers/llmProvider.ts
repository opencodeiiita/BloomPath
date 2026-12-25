export interface GeneratePathwayOptions {
  systemPrompt?: string;
  temperature?: number;
  responseMimeType?: string;
  maxOutputTokens?: number;
}

export interface LLMProvider {
  readonly name: string;

  /** The caller must validate the provider's output before using it as a pathway. */
  generatePathway(
    goal: string,
    options?: GeneratePathwayOptions,
  ): Promise<unknown>;
}
