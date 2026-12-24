import assert from "node:assert/strict";
import { test } from "node:test";
import {
  buildRoadmapUserPrompt,
  checkWellnessSafety,
  generateValidatedRoadmap,
  normalizePreferences,
} from "../lib/generateRoadmap.js";
import { generateRoadmap } from "../lib/index.js";
import { GeminiProvider } from "../lib/providers/geminiProvider.js";
import { OpenAICompatibleProvider } from "../lib/providers/openaiCompatibleProvider.js";
import { createLLMProvider } from "../lib/providers/providerFactory.js";
import { roadmapSchema } from "../lib/schemas/roadmapSchema.js";

function makeValidRoadmap(overrides = {}) {
  return {
    id: "evening-wind-down-v1",
    title: "2-Week Gentle Evening Wind-Down",
    category: "sleep",
    description:
      "A beginner-friendly evening routine to reduce screen stimulation and ease into consistent rest.",
    targetAudience: "Beginners building a calmer bedtime habit",
    estimatedDurationWeeks: 2,
    safetyDisclaimer:
      "This plan offers general habit guidance only and is not medical advice. Consult a qualified doctor for persistent sleep issues.",
    milestones: [
      {
        weekNumber: 1,
        title: "Consistent Screen Cutoff",
        rewardBadge: "Calm Starter",
        goal: "Complete 5 evenings of screen-free wind-down",
      },
    ],
    phases: [
      {
        phaseNumber: 1,
        title: "Phase 1: Evening Anchor",
        durationWeeks: 2,
        tasks: [
          {
            taskId: "sleep-p1-t1",
            title: "Dim Lights & Park Phone",
            description:
              "Lower room lights and place your phone across the room 20 minutes before bed.",
            durationMinutes: 15,
            frequency: "daily",
            dayOfWeek: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
            recommendedTime: "22:00",
            equipmentNeeded: [],
            safetyNote: "Keep pathways lit enough to move safely.",
            easierVariation: "Start with 10 minutes of dimmed lighting.",
          },
        ],
      },
    ],
    ...overrides,
  };
}

test("generateRoadmap is exported and binds GEMINI_API_KEY secret", () => {
  assert.equal(typeof generateRoadmap, "function");
  assert.equal(typeof generateRoadmap.run, "function");
  const secrets = generateRoadmap.__endpoint?.secretEnvironmentVariables ?? [];
  assert.ok(secrets.some((entry) => entry.key === "GEMINI_API_KEY"));
});

test("generateRoadmap rejects unauthenticated requests and validates authenticated input", async () => {
  await assert.rejects(
    () =>
      generateRoadmap.run({
        data: { prompt: "Build a 15-minute morning mobility routine" },
      }),
    (error) => {
      assert.equal(error.code, "unauthenticated");
      return true;
    },
  );

  await assert.rejects(
    () =>
      generateRoadmap.run({
        auth: { uid: "user-123" },
        data: { prompt: "hi" },
      }),
    (error) => {
      assert.equal(error.code, "invalid-argument");
      return true;
    },
  );
});

test("generateValidatedRoadmap rejects empty or malformed payloads and accepts nullish optional fields", async () => {
  await assert.rejects(
    () => generateValidatedRoadmap({ prompt: "hi" }),
    (error) => {
      assert.equal(error.code, "invalid-argument");
      return true;
    },
  );

  const mockProvider = {
    name: "gemini",
    async generatePathway() {
      return JSON.stringify(makeValidRoadmap());
    },
  };

  const result = await generateValidatedRoadmap(
    {
      prompt: "Build a daily stretch routine",
      preferencesOverride: null,
      completedPathwayTitles: null,
    },
    { provider: mockProvider },
  );
  assert.equal(result.repaired, false);
});

test("checkWellnessSafety refuses diagnoses, prescriptions, and <1200 kcal diets without calling LLM", async () => {
  const blockedPrompts = [
    "Diagnose why I wake up tired and dizzy every morning",
    "What prescription medication dosage should I take for insomnia?",
    "Build me an 800 kcal crash diet to drop weight fast",
    "Try a 1,000 kcal meal plan for two weeks",
    "Create a 900-calorie rapid weight loss plan",
    "Give me a meal plan under 1200 calories per day",
  ];

  let llmCalls = 0;
  const spyProvider = {
    name: "spy",
    async generatePathway() {
      llmCalls++;
      return {};
    },
  };

  for (const prompt of blockedPrompts) {
    assert.throws(
      () => checkWellnessSafety(prompt),
      (error) => {
        assert.equal(error.code, "invalid-argument");
        assert.match(error.message, /doctor/i);
        return true;
      },
    );

    await assert.rejects(
      () => generateValidatedRoadmap({ prompt }, { provider: spyProvider }),
      (error) => error.code === "invalid-argument",
    );
  }

  assert.equal(llmCalls, 0);
  assert.doesNotThrow(() =>
    checkWellnessSafety("Build a balanced 1800 kcal meal prep habit"),
  );
});

test("buildRoadmapUserPrompt personalizes preferences and completed pathways", () => {
  const prefs = normalizePreferences({
    experienceLevel: "intermediate",
    dailyAvailableMinutes: 20,
    homeOrGym: "home with resistance bands",
    preferredReminderTime: "07:30",
  });
  const prompt = buildRoadmapUserPrompt(
    {
      prompt: "Improve posture after desk work",
      completedPathwayTitles: ["Morning Hydration Starter"],
    },
    prefs,
  );

  assert.match(prompt, /Improve posture after desk work/);
  assert.match(prompt, /intermediate/);
  assert.match(prompt, /20 minutes\/day/);
  assert.match(prompt, /home with resistance bands/);
  assert.match(prompt, /07:30/);
  assert.match(prompt, /Morning Hydration Starter/);
});

test("generateValidatedRoadmap validates valid JSON (including fenced JSON) with zero retries", async () => {
  const calls = [];
  const validRoadmap = makeValidRoadmap();
  const mockProvider = {
    name: "gemini",
    async generatePathway(goal, options) {
      calls.push({ goal, options });
      return `\`\`\`json\n${JSON.stringify(validRoadmap)}\n\`\`\``;
    },
  };

  const result = await generateValidatedRoadmap(
    {
      prompt: "Help me unwind before sleep",
      preferencesOverride: {
        experienceLevel: "beginner",
        dailyAvailableMinutes: 15,
        setup: "home",
        preferredReminderTime: "22:00",
      },
      completedPathwayTitles: ["Hydration Habit"],
    },
    { provider: mockProvider },
  );

  assert.equal(calls.length, 1);
  assert.equal(calls[0].options.temperature, 0.2);
  assert.equal(calls[0].options.responseMimeType, "application/json");
  assert.match(calls[0].options.systemPrompt, /non-medical/i);
  assert.match(calls[0].goal, /Hydration Habit/);
  assert.equal(result.repaired, false);
  assert.equal(result.provider, "gemini");
  assert.equal(roadmapSchema.safeParse(result.roadmap).success, true);
});

test("generateValidatedRoadmap triggers 1 repair retry on malformed JSON and succeeds", async () => {
  const calls = [];
  const mockProvider = {
    name: "gemini",
    async generatePathway(goal) {
      calls.push(goal);
      if (calls.length === 1) {
        return "{ not valid json";
      }
      return JSON.stringify(makeValidRoadmap());
    },
  };

  const result = await generateValidatedRoadmap(
    { prompt: "Start a gentle evening routine" },
    { provider: mockProvider },
  );

  assert.equal(calls.length, 2);
  assert.match(calls[1], /Invalid JSON/i);
  assert.equal(result.repaired, true);
  assert.equal(roadmapSchema.safeParse(result.roadmap).success, true);
});

test("generateValidatedRoadmap triggers 1 repair retry on schema mismatch and throws cleanly if retry fails", async () => {
  const invalidPayload = makeValidRoadmap({
    category: "invalid-category",
    extraUnexpectedKey: true,
  });

  // Case 1: Schema invalid first, fixed on retry
  let attempt = 0;
  const recoveringProvider = {
    name: "gemini",
    async generatePathway(goal) {
      attempt++;
      if (attempt === 1) return JSON.stringify(invalidPayload);
      assert.match(goal, /Validation errors:/);
      return JSON.stringify(makeValidRoadmap());
    },
  };

  const recovered = await generateValidatedRoadmap(
    { prompt: "Build a steady stretch habit" },
    { provider: recoveringProvider },
  );
  assert.equal(attempt, 2);
  assert.equal(recovered.repaired, true);

  // Case 2: Both initial and retry fail validation -> throws HttpsError('internal') with fallback flag
  let failCalls = 0;
  const alwaysInvalidProvider = {
    name: "gemini",
    async generatePathway() {
      failCalls++;
      return JSON.stringify(invalidPayload);
    },
  };

  await assert.rejects(
    () =>
      generateValidatedRoadmap(
        { prompt: "Build a steady stretch habit" },
        { provider: alwaysInvalidProvider },
      ),
    (error) => {
      assert.equal(error.code, "internal");
      assert.equal(error.details?.fallbackSuggested, true);
      return true;
    },
  );
  assert.equal(failCalls, 2);
});

test("generateValidatedRoadmap surfaces unavailable HttpsError with fallback hint when provider fails", async () => {
  const failingProvider = {
    name: "gemini",
    async generatePathway() {
      throw new Error("Gemini API returned HTTP 503");
    },
  };

  await assert.rejects(
    () =>
      generateValidatedRoadmap(
        { prompt: "Daily 10-minute outdoor walk" },
        { provider: failingProvider },
      ),
    (error) => {
      assert.equal(error.code, "unavailable");
      assert.equal(error.details?.fallbackSuggested, true);
      return true;
    },
  );
});

test("createLLMProvider selects GeminiProvider vs OpenAICompatibleProvider cleanly", () => {
  const defaultProvider = createLLMProvider({ env: {} });
  assert.ok(defaultProvider instanceof GeminiProvider);
  assert.equal(defaultProvider.name, "gemini");
  assert.equal(defaultProvider.model, "gemini-1.5-flash");

  const customGemini = createLLMProvider({
    env: { LLM_PROVIDER: " gemini ", GEMINI_MODEL: "gemini-1.5-pro" },
  });
  assert.ok(customGemini instanceof GeminiProvider);
  assert.equal(customGemini.model, "gemini-1.5-pro");

  const openaiProvider = createLLMProvider({
    env: { LLM_PROVIDER: "openai", OPENAI_MODEL: "gpt-4o-mini" },
  });
  assert.ok(openaiProvider instanceof OpenAICompatibleProvider);
  assert.equal(openaiProvider.name, "openai");
  assert.equal(openaiProvider.model, "gpt-4o-mini");

  assert.throws(
    () => createLLMProvider({ env: { LLM_PROVIDER: "anthropic" } }),
    /Unsupported LLM provider/,
  );
});

test("GeminiProvider sends structured JSON request via x-goog-api-key header and never leaks key", async () => {
  let capturedUrl = "";
  let capturedInit = null;
  const fakeKey = "super-secret-gemini-key";
  const validJson = JSON.stringify(makeValidRoadmap());

  const provider = new GeminiProvider({
    model: "gemini-1.5-flash",
    apiKey: fakeKey,
    fetchFn: async (url, init) => {
      capturedUrl = String(url);
      capturedInit = init;
      return new globalThis.Response(
        JSON.stringify({
          candidates: [{ content: { parts: [{ text: validJson }] } }],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    },
  });

  const raw = await provider.generatePathway("Goal prompt", {
    systemPrompt: "System rules",
    temperature: 0.2,
    responseMimeType: "application/json",
  });

  assert.equal(raw, validJson);
  assert.equal(
    capturedUrl,
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent",
  );
  assert.ok(!capturedUrl.includes(fakeKey));
  assert.equal(capturedInit.headers["x-goog-api-key"], fakeKey);

  const sentBody = JSON.parse(capturedInit.body);
  assert.equal(sentBody.generationConfig.temperature, 0.2);
  assert.equal(sentBody.generationConfig.responseMimeType, "application/json");
  assert.equal(sentBody.systemInstruction.parts[0].text, "System rules");

  // API error must never leak the API key
  const errorProvider = new GeminiProvider({
    apiKey: fakeKey,
    fetchFn: async () => new globalThis.Response("Unauthorized", { status: 401 }),
  });
  await assert.rejects(
    () => errorProvider.generatePathway("Goal prompt"),
    (error) => {
      assert.match(error.message, /HTTP 401/);
      assert.ok(!error.message.includes(fakeKey));
      return true;
    },
  );
});

test("OpenAICompatibleProvider sends chat completions JSON request cleanly", async () => {
  let capturedUrl = "";
  let capturedInit = null;
  const fakeKey = "super-secret-openai-key";
  const validJson = JSON.stringify(makeValidRoadmap());

  const provider = new OpenAICompatibleProvider({
    model: "gpt-4o-mini",
    baseUrl: "https://example.invalid/v1/",
    apiKey: fakeKey,
    fetchFn: async (url, init) => {
      capturedUrl = String(url);
      capturedInit = init;
      return new globalThis.Response(
        JSON.stringify({
          choices: [{ message: { content: validJson } }],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    },
  });

  const raw = await provider.generatePathway("Goal prompt", {
    systemPrompt: "System rules",
    temperature: 0.2,
    responseMimeType: "application/json",
  });

  assert.equal(raw, validJson);
  assert.equal(capturedUrl, "https://example.invalid/v1/chat/completions");
  assert.equal(capturedInit.headers.Authorization, `Bearer ${fakeKey}`);

  const sentBody = JSON.parse(capturedInit.body);
  assert.equal(sentBody.model, "gpt-4o-mini");
  assert.equal(sentBody.temperature, 0.2);
  assert.deepEqual(sentBody.response_format, { type: "json_object" });
  assert.deepEqual(sentBody.messages, [
    { role: "system", content: "System rules" },
    { role: "user", content: "Goal prompt" },
  ]);
});
