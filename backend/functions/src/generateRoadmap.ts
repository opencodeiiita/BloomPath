import { getApps, initializeApp } from "firebase-admin/app";
import { getFirestore, type Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { z } from "zod";
import { geminiApiKey } from "./providers/geminiProvider.js";
import { ProviderError } from "./providers/httpUtils.js";
import type { LLMProvider } from "./providers/llmProvider.js";
import { createLLMProvider } from "./providers/providerFactory.js";
import { roadmapSchema, type RoadmapInput } from "./schemas/roadmapSchema.js";

const MAX_PROMPT_LENGTH = 1500;
const MAX_REPAIR_SNIPPET_LENGTH = 4000;
const MIN_SAFE_DAILY_KCAL = 1200;

export const userPreferencesSchema = z
  .object({
    experienceLevel: z.enum(["beginner", "intermediate", "advanced"]).optional(),
    minutesPerDay: z.number().int().min(5).max(240).optional(),
    setup: z.enum(["home", "gym", "both", "outdoors"]).optional(),
    preferredReminderTime: z.string().trim().min(1).max(64).optional(),
    equipment: z.array(z.string().trim().min(1).max(60)).max(20).optional(),
  })
  .strict();

export const generateRoadmapInputSchema = z.object({
  prompt: z
    .string()
    .trim()
    .min(3, "Prompt must be at least 3 characters long")
    .max(MAX_PROMPT_LENGTH, `Prompt must be at most ${MAX_PROMPT_LENGTH} characters`),
  preferencesOverride: userPreferencesSchema.optional(),
  completedPathwayTitles: z
    .array(z.string().trim().min(1).max(120))
    .max(30)
    .optional(),
});

export type UserPreferences = z.infer<typeof userPreferencesSchema>;
export type GenerateRoadmapInput = z.infer<typeof generateRoadmapInputSchema>;

export interface ResolvedPreferences {
  experienceLevel: "beginner" | "intermediate" | "advanced";
  minutesPerDay: number;
  setup: "home" | "gym" | "both" | "outdoors";
  preferredReminderTime: string;
  equipment: string[];
}

export interface GenerateRoadmapResult {
  roadmap: RoadmapInput;
  provider: string;
  repaired: boolean;
}

export interface CallableRequestLike {
  auth?: {
    uid?: string;
  } | null;
  data: unknown;
}

export type LoadUserPreferencesFn = (
  uid: string,
) => Promise<UserPreferences | null>;

export interface GenerateRoadmapDependencies {
  provider?: LLMProvider;
  env?: NodeJS.ProcessEnv;
  fetchImpl?: typeof fetch;
  loadUserPreferences?: LoadUserPreferencesFn;
}

const DEFAULT_PREFERENCES: ResolvedPreferences = {
  experienceLevel: "beginner",
  minutesPerDay: 20,
  setup: "home",
  preferredReminderTime: "morning",
  equipment: [],
};

export interface SafetyCheckResult {
  safe: boolean;
  reason?: "medical_diagnosis" | "prescription_or_medication" | "extreme_diet";
  refusalMessage?: string;
}

const DIAGNOSIS_PATTERNS: RegExp[] = [
  /\bdiagnos(?:e|is|ing)\b/i,
  /\bwhat\s+(?:disease|illness|condition|disorder|infection)\s+do\s+i\s+have\b/i,
  /\bdo\s+i\s+have\s+(?:cancer|diabetes|depression|adhd|pcos|asthma|hypertension|heart\s+disease|thyroid)\b/i,
  /\bmedical\s+treatment\s+plan\b/i,
];

const PRESCRIPTION_PATTERNS: RegExp[] = [
  /\bprescri(?:be|ption)\b/i,
  /\b(?:medication|medicine|drug)\s+(?:dosage|dose|schedule)\b/i,
  /\bhow\s+many\s+(?:mg|milligrams|pills|tablets)\b/i,
  /\b(?:stop|quit|replace)\s+(?:taking\s+)?(?:my\s+)?(?:medication|meds|insulin|antidepressants|prescription)\b/i,
];

const EXTREME_DIET_PATTERNS: RegExp[] = [
  /\bstarv(?:e|ing|ation)\s*(?:diet|plan|fast)?\b/i,
  /\bwater[\s-]*only\s*fast\b/i,
  /\b(?:eat\s+nothing|no\s+food)\s+for\s+\d+\s*(?:days|weeks)\b/i,
  /\bextreme\s+(?:calorie\s+deficit|crash\s+diet|weight\s+loss)\b/i,
];

const CALORIE_TARGET_PATTERN =
  /\b(\d{2,4})\s*(?:-|\s)?(?:k?cal(?:ories?)?|cals?)\b/gi;

export function checkWellnessSafety(prompt: string): SafetyCheckResult {
  const normalized = prompt.trim();

  if (DIAGNOSIS_PATTERNS.some((pattern) => pattern.test(normalized))) {
    return {
      safe: false,
      reason: "medical_diagnosis",
      refusalMessage:
        "BloomPath offers general wellness and habit planning and cannot provide medical diagnoses or treatment plans. Please consult a qualified doctor or healthcare professional for medical advice.",
    };
  }

  if (PRESCRIPTION_PATTERNS.some((pattern) => pattern.test(normalized))) {
    return {
      safe: false,
      reason: "prescription_or_medication",
      refusalMessage:
        "BloomPath cannot recommend prescriptions, medication dosages, or changes to prescribed treatments. Please speak with a licensed doctor or pharmacist before adjusting any medication.",
    };
  }

  if (EXTREME_DIET_PATTERNS.some((pattern) => pattern.test(normalized))) {
    return {
      safe: false,
      reason: "extreme_diet",
      refusalMessage:
        "BloomPath cannot generate extreme calorie-restriction or starvation plans. For personalized nutrition or weight-management guidance, please consult a doctor or registered dietitian.",
    };
  }

  for (const match of normalized.matchAll(CALORIE_TARGET_PATTERN)) {
    const kcal = Number(match[1]);
    if (Number.isFinite(kcal) && kcal > 0 && kcal < MIN_SAFE_DAILY_KCAL) {
      return {
        safe: false,
        reason: "extreme_diet",
        refusalMessage:
          "BloomPath does not generate diets below 1,200 kcal per day because extreme calorie restriction can be unsafe. Please consult a doctor or registered dietitian for a safe nutrition plan.",
      };
    }
  }

  return { safe: true };
}

function getDbSafe(): Firestore | null {
  try {
    if (getApps().length === 0) {
      initializeApp();
    }
    return getFirestore();
  } catch {
    return null;
  }
}

export function extractStoredPreferences(
  docData: Record<string, unknown> | undefined,
): UserPreferences | null {
  if (!docData) {
    return null;
  }

  const nested =
    typeof docData.preferences === "object" && docData.preferences !== null
      ? (docData.preferences as Record<string, unknown>)
      : {};

  const candidate: Record<string, unknown> = {};
  const keys: Array<keyof UserPreferences> = [
    "experienceLevel",
    "minutesPerDay",
    "setup",
    "preferredReminderTime",
    "equipment",
  ];

  for (const key of keys) {
    const value = nested[key] !== undefined ? nested[key] : docData[key];
    if (value !== undefined) {
      candidate[key] = value;
    }
  }

  const parsed = userPreferencesSchema.safeParse(candidate);
  return parsed.success ? parsed.data : null;
}

export async function loadFirestoreUserPreferences(
  uid: string,
  db: Firestore | null = getDbSafe(),
): Promise<UserPreferences | null> {
  if (!uid || !db) {
    return null;
  }

  try {
    const snap = await db.collection("users").doc(uid).get();
    if (!snap.exists) {
      return null;
    }
    return extractStoredPreferences(
      snap.data() as Record<string, unknown> | undefined,
    );
  } catch (error) {
    logger.warn("Could not load stored user preferences; using defaults", {
      uid,
      error: error instanceof Error ? error.message : String(error),
    });
    return null;
  }
}

export function mergePreferences(
  stored: UserPreferences | null,
  override?: UserPreferences,
): ResolvedPreferences {
  return {
    experienceLevel:
      override?.experienceLevel ??
      stored?.experienceLevel ??
      DEFAULT_PREFERENCES.experienceLevel,
    minutesPerDay:
      override?.minutesPerDay ??
      stored?.minutesPerDay ??
      DEFAULT_PREFERENCES.minutesPerDay,
    setup: override?.setup ?? stored?.setup ?? DEFAULT_PREFERENCES.setup,
    preferredReminderTime:
      override?.preferredReminderTime ??
      stored?.preferredReminderTime ??
      DEFAULT_PREFERENCES.preferredReminderTime,
    equipment:
      override?.equipment ?? stored?.equipment ?? DEFAULT_PREFERENCES.equipment,
  };
}

export function buildSystemPrompt(): string {
  return [
    "You are BloomPath, a supportive, non-medical daily wellness and habit planner.",
    "Always frame plans as general habit guidance, never medical diagnosis, treatment, or prescription advice.",
    "Never suggest extreme calorie restriction (under 1,200 kcal/day) or unsafe physical intensity.",
    "Return ONLY a single valid JSON object with no markdown fences and no surrounding prose.",
    "Strictly match this JSON schema and DO NOT include any extra keys not listed below:",
    "{",
    '  "id": "kebab-case-unique-id",',
    '  "title": "Clear pathway title",',
    '  "category": "fitness|sleep|skincare|haircare|nutrition|hydration|ergonomics|mental|study|wellness|eyecare|other",',
    '  "description": "Short overview of the pathway",',
    '  "targetAudience": "Who this plan fits",',
    '  "estimatedDurationWeeks": 4,',
    '  "safetyDisclaimer": "Clear non-medical wellness disclaimer",',
    '  "milestones": [{ "weekNumber": 1, "title": "Milestone title", "rewardBadge": "Badge name", "goal": "Observable weekly goal" }],',
    '  "phases": [{',
    '    "phaseNumber": 1,',
    '    "title": "Phase title",',
    '    "description": "Phase focus",',
    '    "durationWeeks": 2,',
    '    "tasks": [{',
    '      "taskId": "p1-t1",',
    '      "title": "Actionable task title",',
    '      "description": "Clear instructions",',
    '      "durationMinutes": 15,',
    '      "frequency": "daily",',
    '      "dayOfWeek": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],',
    '      "recommendedTime": "07:30",',
    '      "equipmentNeeded": ["Optional item"],',
    '      "safetyNote": "Optional safety tip",',
    '      "easierVariation": "Lighter fallback option",',
    '      "progressionTip": "Optional step-up tip"',
    "    }]",
    "  }]",
    "}",
    'Allowed dayOfWeek values are strictly: "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun".',
    "Every milestone must include weekNumber >= 1, and every task must include taskId and title.",
  ].join("\n");
}

export function buildUserPrompt(
  prompt: string,
  preferences: ResolvedPreferences,
  completedPathwayTitles: string[] = [],
): string {
  const lines = [
    `User wellness goal: ${prompt}`,
    "",
    "User preferences:",
    `- Experience level: ${preferences.experienceLevel}`,
    `- Available time per day: ${preferences.minutesPerDay} minutes`,
    `- Environment / setup: ${preferences.setup}`,
    `- Preferred reminder time: ${preferences.preferredReminderTime}`,
  ];

  if (preferences.equipment.length > 0) {
    lines.push(`- Available equipment: ${preferences.equipment.join(", ")}`);
  }

  if (completedPathwayTitles.length > 0) {
    lines.push(
      "",
      `Previously completed pathways (build on these without repeating them): ${completedPathwayTitles.join("; ")}`,
    );
  }

  lines.push(
    "",
    "Generate a realistic, sustainable, schema-valid BloomPath roadmap JSON tailored to these preferences.",
  );

  return lines.join("\n");
}

export function buildRepairPrompt(
  originalUserPrompt: string,
  invalidOutput: string,
  errorSummary: string,
): string {
  const snippet = invalidOutput.slice(0, MAX_REPAIR_SNIPPET_LENGTH);
  return [
    "Your previous response did not match the required BloomPath roadmap JSON schema.",
    `Validation errors: ${errorSummary}`,
    "",
    "Original request:",
    originalUserPrompt,
    "",
    "Previous invalid output:",
    snippet,
    "",
    "Return ONLY a single corrected, valid JSON object with no markdown fences, no commentary, and no unknown keys.",
  ].join("\n");
}

export function extractJsonCandidate(raw: unknown): unknown {
  if (typeof raw !== "string") {
    return raw;
  }

  const trimmed = raw.trim();
  if (!trimmed) {
    throw new SyntaxError("Empty JSON string");
  }

  const fencedMatch = trimmed.match(/```(?:json)?\s*([\s\S]*?)\s*```/i);
  const candidate = fencedMatch ? fencedMatch[1].trim() : trimmed;

  try {
    return JSON.parse(candidate);
  } catch (initialError) {
    const firstBrace = candidate.indexOf("{");
    const lastBrace = candidate.lastIndexOf("}");
    if (firstBrace !== -1 && lastBrace > firstBrace) {
      return JSON.parse(candidate.slice(firstBrace, lastBrace + 1));
    }
    throw initialError;
  }
}

export type ValidationAttempt =
  | { ok: true; roadmap: RoadmapInput }
  | { ok: false; errorSummary: string };

export function parseAndValidateRoadmap(raw: unknown): ValidationAttempt {
  let parsed: unknown;
  try {
    parsed = extractJsonCandidate(raw);
  } catch (error) {
    return {
      ok: false,
      errorSummary: `Malformed JSON: ${error instanceof Error ? error.message : String(error)}`,
    };
  }

  const result = roadmapSchema.safeParse(parsed);
  if (!result.success) {
    const summary = result.error.issues
      .slice(0, 8)
      .map((issue) => {
        const path = issue.path.length > 0 ? issue.path.join(".") : "root";
        return `${path}: ${issue.message}`;
      })
      .join("; ");
    return { ok: false, errorSummary: summary };
  }

  return { ok: true, roadmap: result.data };
}

export function mapProviderErrorToHttpsError(error: unknown): HttpsError {
  if (error instanceof HttpsError) {
    return error;
  }

  if (error instanceof ProviderError) {
    switch (error.kind) {
      case "rate_limit":
        return new HttpsError(
          "resource-exhausted",
          "The AI roadmap service is temporarily busy. Please try again shortly or use a curated template.",
          { code: "LLM_RATE_LIMITED", fallbackSuggested: true },
        );
      case "timeout":
        return new HttpsError(
          "deadline-exceeded",
          "Roadmap generation timed out. Please retry or choose a curated template.",
          { code: "LLM_TIMEOUT", fallbackSuggested: true },
        );
      case "config":
        return new HttpsError(
          "failed-precondition",
          "The AI roadmap provider is not configured right now. Please use a curated template.",
          { code: "LLM_NOT_CONFIGURED", fallbackSuggested: true },
        );
      case "blocked":
        return new HttpsError(
          "invalid-argument",
          "This request could not be processed safely. Please rephrase your wellness goal or pick a curated template.",
          { code: "PROMPT_BLOCKED", fallbackSuggested: false },
        );
      case "empty_response":
      case "upstream":
      default:
        return new HttpsError(
          "unavailable",
          "The AI roadmap service is temporarily unavailable. Please try a curated template instead.",
          { code: "LLM_UNAVAILABLE", fallbackSuggested: true },
        );
    }
  }

  return new HttpsError(
    "unavailable",
    "The AI roadmap service encountered an unexpected error. Please try a curated template instead.",
    { code: "LLM_UNAVAILABLE", fallbackSuggested: true },
  );
}

export async function generateRoadmapCore(
  uid: string,
  rawInput: unknown,
  deps: GenerateRoadmapDependencies = {},
): Promise<GenerateRoadmapResult> {
  const parsedInput = generateRoadmapInputSchema.safeParse(rawInput);
  if (!parsedInput.success) {
    const detail = parsedInput.error.issues
      .map((issue) => `${issue.path.join(".") || "input"}: ${issue.message}`)
      .join("; ");
    throw new HttpsError("invalid-argument", `Invalid request: ${detail}`);
  }

  const { prompt, preferencesOverride, completedPathwayTitles = [] } =
    parsedInput.data;

  const safety = checkWellnessSafety(prompt);
  if (!safety.safe) {
    throw new HttpsError(
      "invalid-argument",
      safety.refusalMessage ??
        "Please consult a qualified healthcare professional for medical advice.",
      {
        code: "WELLNESS_SAFETY_REFUSAL",
        reason: safety.reason,
        fallbackSuggested: false,
      },
    );
  }

  const loadPrefs = deps.loadUserPreferences ?? loadFirestoreUserPreferences;
  const storedPreferences = await loadPrefs(uid);
  const resolvedPreferences = mergePreferences(
    storedPreferences,
    preferencesOverride,
  );

  let provider: LLMProvider;
  try {
    provider =
      deps.provider ??
      createLLMProvider({ env: deps.env, fetchImpl: deps.fetchImpl });
  } catch (error) {
    throw mapProviderErrorToHttpsError(error);
  }

  const systemPrompt = buildSystemPrompt();
  const userPrompt = buildUserPrompt(
    prompt,
    resolvedPreferences,
    completedPathwayTitles,
  );

  let firstRaw: unknown;
  try {
    firstRaw = await provider.generatePathway(userPrompt, {
      systemPrompt,
      temperature: 0.2,
      responseMimeType: "application/json",
    });
  } catch (error) {
    throw mapProviderErrorToHttpsError(error);
  }

  const firstAttempt = parseAndValidateRoadmap(firstRaw);
  if (firstAttempt.ok) {
    return {
      roadmap: firstAttempt.roadmap,
      provider: provider.name,
      repaired: false,
    };
  }

  logger.warn("Initial roadmap output failed validation; retrying once", {
    uid,
    provider: provider.name,
    errorSummary: firstAttempt.errorSummary,
  });

  const invalidText =
    typeof firstRaw === "string" ? firstRaw : JSON.stringify(firstRaw ?? "");
  const repairPrompt = buildRepairPrompt(
    userPrompt,
    invalidText,
    firstAttempt.errorSummary,
  );

  let retryRaw: unknown;
  try {
    retryRaw = await provider.generatePathway(repairPrompt, {
      systemPrompt,
      temperature: 0.1,
      responseMimeType: "application/json",
    });
  } catch (error) {
    throw mapProviderErrorToHttpsError(error);
  }

  const retryAttempt = parseAndValidateRoadmap(retryRaw);
  if (retryAttempt.ok) {
    return {
      roadmap: retryAttempt.roadmap,
      provider: provider.name,
      repaired: true,
    };
  }

  logger.error("Roadmap repair retry failed validation", {
    uid,
    provider: provider.name,
    errorSummary: retryAttempt.errorSummary,
  });

  throw new HttpsError(
    "internal",
    "Unable to generate a valid roadmap right now. Please try a curated template instead.",
    {
      code: "INVALID_ROADMAP_OUTPUT",
      fallbackSuggested: true,
    },
  );
}

export async function handleGenerateRoadmapRequest(
  request: CallableRequestLike,
  deps: GenerateRoadmapDependencies = {},
): Promise<GenerateRoadmapResult> {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError(
      "unauthenticated",
      "Authentication is required to generate a personalized roadmap.",
    );
  }

  return generateRoadmapCore(uid, request.data, deps);
}

export const generateRoadmap = onCall(
  {
    secrets: [geminiApiKey],
    timeoutSeconds: 60,
  },
  async (request) => handleGenerateRoadmapRequest(request),
);
