import { logger } from "firebase-functions";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { z } from "zod";
import { geminiApiKey } from "./providers/geminiProvider.js";
import type { LLMProvider } from "./providers/llmProvider.js";
import { createLLMProvider } from "./providers/providerFactory.js";
import { roadmapSchema, type RoadmapInput } from "./schemas/roadmapSchema.js";

const MAX_REPAIR_RAW_CHARS = 4000;

export const preferencesOverrideSchema = z.object({
  experienceLevel: z.string().trim().min(1).max(40).nullish(),
  dailyAvailableMinutes: z.number().int().min(5).max(240).nullish(),
  minutesPerDay: z.number().int().min(5).max(240).nullish(),
  setup: z.string().trim().min(1).max(60).nullish(),
  homeOrGym: z.string().trim().min(1).max(60).nullish(),
  equipmentSetup: z.string().trim().min(1).max(60).nullish(),
  preferredReminderTime: z.string().trim().min(1).max(20).nullish(),
});

export const generateRoadmapInputSchema = z.object({
  prompt: z.string().trim().min(3).max(1000),
  preferencesOverride: preferencesOverrideSchema.nullish(),
  completedPathwayTitles: z
    .array(z.string().trim().min(1).max(120))
    .max(25)
    .nullish(),
});

export type PreferencesOverride = z.infer<typeof preferencesOverrideSchema>;
export type GenerateRoadmapInput = z.infer<typeof generateRoadmapInputSchema>;

export interface NormalizedPreferences {
  experienceLevel: string;
  dailyAvailableMinutes: number;
  setup: string;
  preferredReminderTime: string;
}

export interface GenerateRoadmapResult {
  roadmap: RoadmapInput;
  provider: string;
  repaired: boolean;
}

export interface GenerateRoadmapDeps {
  provider?: LLMProvider;
  env?: NodeJS.ProcessEnv;
}

const DIAGNOSIS_PATTERN =
  /\b(diagnose|medical diagnosis|what disease|what illness|do i have\s+(?:diabetes|cancer|adhd|depression|asthma|hypertension|thyroid|pcos|anxiety disorder))\b/i;

const PRESCRIPTION_PATTERN =
  /\b(prescribe|prescription|what\s+(?:medication|medicine|drug|pill|antibiotic|antidepressant|steroid|dosage)|dose of\s+[a-z]+)/i;

const EXTREME_DIET_PHRASE_PATTERN =
  /\b(starvation diet|water[- ]only fast|zero[- ]calorie diet|crash diet)\b/i;

const CALORIE_MENTION_PATTERN =
  /\b(\d{1,3}(?:,\d{3})+|\d{1,5})[\s-]*(?:k?cal(?:ories?)?)\b/gi;
const UPPER_BOUND_CALORIE_PATTERN =
  /\b(?:under|below|less than|at most|max(?:imum)?)\s*(\d{1,3}(?:,\d{3})+|\d{1,5})[\s-]*(?:k?cal(?:ories?)?)\b/gi;

/**
 * Enforces AI_POLICY.md wellness-only guardrails before any model call.
 * Refuses diagnoses, prescriptions, and extreme (< 1200 kcal) diet requests.
 */
export function checkWellnessSafety(prompt: string): void {
  const normalized = prompt.trim();

  let hasExtremeCalories = EXTREME_DIET_PHRASE_PATTERN.test(normalized);
  if (!hasExtremeCalories) {
    for (const match of normalized.matchAll(CALORIE_MENTION_PATTERN)) {
      const kcal = Number(match[1].replaceAll(",", ""));
      if (Number.isFinite(kcal) && kcal < 1200) {
        hasExtremeCalories = true;
        break;
      }
    }
  }
  if (!hasExtremeCalories) {
    for (const match of normalized.matchAll(UPPER_BOUND_CALORIE_PATTERN)) {
      const kcal = Number(match[1].replaceAll(",", ""));
      if (Number.isFinite(kcal) && kcal <= 1200) {
        hasExtremeCalories = true;
        break;
      }
    }
  }

  if (
    DIAGNOSIS_PATTERN.test(normalized) ||
    PRESCRIPTION_PATTERN.test(normalized) ||
    hasExtremeCalories
  ) {
    throw new HttpsError(
      "invalid-argument",
      "BloomPath provides general wellness and habit guidance only and cannot diagnose conditions, suggest prescriptions, or create extreme calorie plans (< 1200 kcal). Please consult a qualified doctor for medical advice.",
      { code: "WELLNESS_SAFETY_REFUSAL" },
    );
  }
}

export function normalizePreferences(
  override?: PreferencesOverride | null,
): NormalizedPreferences {
  return {
    experienceLevel: override?.experienceLevel ?? "beginner",
    dailyAvailableMinutes:
      override?.dailyAvailableMinutes ?? override?.minutesPerDay ?? 15,
    setup:
      override?.setup ??
      override?.homeOrGym ??
      override?.equipmentSetup ??
      "home (minimal or no equipment)",
    preferredReminderTime: override?.preferredReminderTime ?? "09:00",
  };
}

export function buildRoadmapSystemPrompt(): string {
  return [
    "You are BloomPath, a supportive non-medical daily habit and self-care planner.",
    "Never diagnose medical conditions, recommend medications/prescriptions, or suggest extreme diets under 1200 kcal.",
    "Always include a clear non-medical safetyDisclaimer field.",
    "Return ONLY valid JSON matching this exact strict schema (no markdown fences, no unknown keys):",
    "{",
    '  "id": "kebab-case-slug",',
    '  "title": "Short clear title",',
    '  "category": "one of: fitness | sleep | skincare | haircare | nutrition | hydration | ergonomics | mental | study | wellness | eyecare | other",',
    '  "description": "1-2 sentence overview",',
    '  "targetAudience": "who this fits",',
    '  "estimatedDurationWeeks": 2,',
    '  "safetyDisclaimer": "General habit guidance only, not medical advice...",',
    '  "milestones": [{ "weekNumber": 1, "title": "Milestone title", "rewardBadge": "Badge name", "goal": "Goal summary" }],',
    '  "phases": [{',
    '    "phaseNumber": 1,',
    '    "title": "Phase 1: ...",',
    '    "durationWeeks": 1,',
    '    "tasks": [{',
    '      "taskId": "p1-t1",',
    '      "title": "Task title",',
    '      "description": "Actionable instructions",',
    '      "durationMinutes": 10,',
    '      "frequency": "daily",',
    '      "dayOfWeek": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],',
    '      "recommendedTime": "09:00",',
    '      "equipmentNeeded": [],',
    '      "safetyNote": "Optional brief safety tip",',
    '      "easierVariation": "Optional gentler option"',
    "    }]",
    "  }]",
    "}",
  ].join("\n");
}

export function buildRoadmapUserPrompt(
  input: GenerateRoadmapInput,
  preferences: NormalizedPreferences,
): string {
  const completedList =
    input.completedPathwayTitles && input.completedPathwayTitles.length > 0
      ? input.completedPathwayTitles.join(", ")
      : "None yet";

  return [
    `Goal: ${input.prompt}`,
    "User preferences:",
    `- Experience level: ${preferences.experienceLevel}`,
    `- Time budget: ${preferences.dailyAvailableMinutes} minutes/day`,
    `- Setup/environment: ${preferences.setup}`,
    `- Preferred reminder time: ${preferences.preferredReminderTime}`,
    `- Already completed pathways (avoid repeating these): ${completedList}`,
    "Create a realistic, sustainable multi-phase daily roadmap tailored to these constraints.",
  ].join("\n");
}

function stripMarkdownFences(raw: string): string {
  const trimmed = raw.trim();
  const fenced = trimmed.match(/^```(?:json)?\s*([\s\S]*?)\s*```$/i);
  return fenced ? fenced[1].trim() : trimmed;
}

function formatZodIssues(error: z.ZodError): string {
  return error.issues
    .slice(0, 8)
    .map((issue) => {
      const path = issue.path.length > 0 ? issue.path.join(".") : "(root)";
      return `${path}: ${issue.message}`;
    })
    .join("; ");
}

function toRawText(rawOutput: unknown): string {
  if (typeof rawOutput === "string") return rawOutput;
  try {
    return JSON.stringify(rawOutput);
  } catch {
    return String(rawOutput);
  }
}

type ParseValidationOutcome =
  | { ok: true; data: RoadmapInput }
  | { ok: false; errorSummary: string; rawText: string };

export function parseAndValidateRoadmap(
  rawOutput: unknown,
): ParseValidationOutcome {
  const rawText = toRawText(rawOutput);
  let parsed: unknown;

  if (typeof rawOutput === "string") {
    const cleaned = stripMarkdownFences(rawOutput);
    try {
      parsed = JSON.parse(cleaned);
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      return {
        ok: false,
        errorSummary: `Invalid JSON: ${message}`,
        rawText,
      };
    }
  } else {
    parsed = rawOutput;
  }

  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
    return {
      ok: false,
      errorSummary: "Expected a JSON object matching roadmapSchema",
      rawText,
    };
  }

  const result = roadmapSchema.safeParse(parsed);
  if (!result.success) {
    return {
      ok: false,
      errorSummary: formatZodIssues(result.error),
      rawText,
    };
  }

  return { ok: true, data: result.data };
}

export function buildRepairPrompt(
  originalUserPrompt: string,
  previousRawOutput: string,
  validationError: string,
): string {
  const truncatedOutput = previousRawOutput.slice(0, MAX_REPAIR_RAW_CHARS);
  return [
    "Your previous JSON response failed strict schema validation.",
    `Validation errors: ${validationError}`,
    "Original request:",
    originalUserPrompt,
    "Previous invalid output:",
    truncatedOutput,
    "Return ONLY a corrected JSON object matching roadmapSchema with no extra keys or markdown fences.",
  ].join("\n\n");
}

async function callProviderSafely(
  provider: LLMProvider,
  prompt: string,
  systemPrompt: string,
): Promise<unknown> {
  try {
    return await provider.generatePathway(prompt, {
      systemPrompt,
      temperature: 0.2,
      responseMimeType: "application/json",
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    logger.warn("LLM provider call failed during generateRoadmap", {
      provider: provider.name,
      error: message,
    });
    throw new HttpsError(
      "unavailable",
      "Roadmap generation is temporarily unavailable. Please try a curated template instead.",
      { fallbackSuggested: true },
    );
  }
}

/**
 * Validates input, enforces wellness safety guardrails, calls the configured
 * LLMProvider, validates output against `roadmapSchema`, and retries once with
 * a targeted repair prompt if the first response fails JSON/schema validation.
 */
export async function generateValidatedRoadmap(
  rawInput: unknown,
  deps: GenerateRoadmapDeps = {},
): Promise<GenerateRoadmapResult> {
  const inputResult = generateRoadmapInputSchema.safeParse(rawInput);
  if (!inputResult.success) {
    throw new HttpsError(
      "invalid-argument",
      `Invalid roadmap request: ${formatZodIssues(inputResult.error)}`,
    );
  }

  const input = inputResult.data;
  checkWellnessSafety(input.prompt);

  const preferences = normalizePreferences(input.preferencesOverride);
  const systemPrompt = buildRoadmapSystemPrompt();
  const userPrompt = buildRoadmapUserPrompt(input, preferences);

  let provider: LLMProvider;
  try {
    provider = deps.provider ?? createLLMProvider({ env: deps.env });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    logger.error("Failed to initialize configured LLM provider", {
      error: message,
    });
    throw new HttpsError(
      "failed-precondition",
      "Roadmap generator is not configured properly. Please try a curated template instead.",
      { fallbackSuggested: true },
    );
  }

  const firstOutput = await callProviderSafely(
    provider,
    userPrompt,
    systemPrompt,
  );
  const firstValidation = parseAndValidateRoadmap(firstOutput);
  if (firstValidation.ok) {
    return {
      roadmap: firstValidation.data,
      provider: provider.name,
      repaired: false,
    };
  }

  logger.info("Initial LLM roadmap failed validation; running repair retry", {
    provider: provider.name,
    error: firstValidation.errorSummary,
  });

  const repairPrompt = buildRepairPrompt(
    userPrompt,
    firstValidation.rawText,
    firstValidation.errorSummary,
  );
  const retryOutput = await callProviderSafely(
    provider,
    repairPrompt,
    systemPrompt,
  );
  const retryValidation = parseAndValidateRoadmap(retryOutput);

  if (retryValidation.ok) {
    return {
      roadmap: retryValidation.data,
      provider: provider.name,
      repaired: true,
    };
  }

  logger.warn("LLM roadmap failed validation after repair retry", {
    provider: provider.name,
    error: retryValidation.errorSummary,
  });

  throw new HttpsError(
    "internal",
    "Generated roadmap failed format validation after retry. Please try a curated template instead.",
    {
      fallbackSuggested: true,
      validationError: retryValidation.errorSummary,
    },
  );
}

export const generateRoadmap = onCall(
  {
    secrets: [geminiApiKey],
    timeoutSeconds: 60,
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError(
        "unauthenticated",
        "Sign in is required to generate a personalized roadmap.",
      );
    }

    return generateValidatedRoadmap(request.data);
  },
);
