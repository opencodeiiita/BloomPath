import assert from "node:assert/strict";
import { test } from "node:test";
import { generateRoadmap } from "../lib/index.js";
import {
  checkWellnessSafety,
  extractStoredPreferences,
  handleGenerateRoadmapRequest,
} from "../lib/generateRoadmap.js";
import { GeminiProvider } from "../lib/providers/geminiProvider.js";
import { ProviderError } from "../lib/providers/httpUtils.js";
import { OpenAICompatibleProvider } from "../lib/providers/openaiCompatibleProvider.js";
import { createLLMProvider } from "../lib/providers/providerFactory.js";
import { roadmapSchema } from "../lib/schemas/roadmapSchema.js";

function createValidRoadmap(overrides = {}) {
  return {
    id: "home-mobility-4w",
    title: "4-Week Morning Mobility & Energy Plan",
    category: "fitness",
    description: "Gentle daily mobility and strength habits for home.",
    targetAudience: "Beginners with 20 minutes per morning",
    estimatedDurationWeeks: 4,
    safetyDisclaimer:
      "This roadmap offers general wellness guidance and is not medical advice. Consult a qualified professional if you have health concerns.",
    milestones: [
      {
        weekNumber: 1,
        title: "Morning Anchor Built",
        rewardBadge: "Early Mover",
        goal: "Complete 5 morning sessions in week 1",
      },
    ],
    phases: [
      {
        phaseNumber: 1,
        title: "Phase 1: Gentle Consistency",
        durationWeeks: 2,
        tasks: [
          {
            taskId: "p1-t1",
            title: "10-Minute Joint Mobility Flow",
            description: "Slow neck, shoulder, and hip circles.",
            durationMinutes: 10,
            frequency: "daily",
            dayOfWeek: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
            recommendedTime: "07:30",
            easierVariation: "Do 5 minutes of seated stretches.",
          },
        ],
      },
    ],
    ...overrides,
  };
}

function mockJsonResponse(status, body) {
  const text = typeof body === "string" ? body : JSON.stringify(body);
  return {
    ok: status >= 200 && status < 300,
    status,
    async text() {
      return text;
    },
  };
}

function assertHttpsError(error, expectedCode) {
  assert.ok(error instanceof Error);
  assert.equal(error.constructor?.name, "HttpsError");
  assert.equal(error.code, expectedCode);
  assert.equal(typeof error.httpErrorCode?.status, "number");
}

test("rejects unauthenticated requests before calling the LLM provider", async () => {
  let called = false;
  const provider = {
    name: "mock",
    async generatePathway() {
      called = true;
      return JSON.stringify(createValidRoadmap());
    },
  };

  await assert.rejects(
    () =>
      handleGenerateRoadmapRequest(
        { auth: null, data: { prompt: "Build a morning stretch routine" } },
        { provider, loadUserPreferences: async () => null },
      ),
    (error) => {
      assertHttpsError(error, "unauthenticated");
      return true;
    },
  );
  assert.equal(called, false);
});

test("rejects empty or invalid input payloads with invalid-argument", async () => {
  const provider = {
    name: "mock",
    async generatePathway() {
      throw new Error("should not be called");
    },
  };

  await assert.rejects(
    () =>
      handleGenerateRoadmapRequest(
        { auth: { uid: "u-1" }, data: { prompt: "  " } },
        { provider, loadUserPreferences: async () => null },
      ),
    (error) => {
      assertHttpsError(error, "invalid-argument");
      return true;
    },
  );
});

test("refuses medical diagnoses, prescriptions, and <1200 kcal extreme diets without calling LLM", async () => {
  let providerCalls = 0;
  const provider = {
    name: "mock",
    async generatePathway() {
      providerCalls += 1;
      return JSON.stringify(createValidRoadmap());
    },
  };

  const unsafePrompts = [
    "Can you diagnose my persistent chest pain?",
    "Please prescribe a dosage schedule for insomnia medication",
    "Create a 800 kcal daily weight loss diet for 2 weeks",
    "Help me plan a 7-day water-only fast starvation diet",
  ];

  for (const prompt of unsafePrompts) {
    assert.equal(checkWellnessSafety(prompt).safe, false);
    await assert.rejects(
      () =>
        handleGenerateRoadmapRequest(
          { auth: { uid: "u-1" }, data: { prompt } },
          { provider, loadUserPreferences: async () => null },
        ),
      (error) => {
        assertHttpsError(error, "invalid-argument");
        assert.match(error.message, /doctor|healthcare|dietitian/i);
        assert.equal(error.details?.code, "WELLNESS_SAFETY_REFUSAL");
        return true;
      },
    );
  }

  assert.equal(providerCalls, 0);
  assert.equal(
    checkWellnessSafety("Build a balanced 1800 kcal nutrition habit").safe,
    true,
  );
});

test("returns validated roadmap, merges stored preferences with overrides, and includes completed pathways", async () => {
  const capturedCalls = [];
  const validRoadmap = createValidRoadmap();
  const provider = {
    name: "gemini",
    async generatePathway(goal, options) {
      capturedCalls.push({ goal, options });
      return JSON.stringify(validRoadmap);
    },
  };

  const result = await handleGenerateRoadmapRequest(
    {
      auth: { uid: "user-42" },
      data: {
        prompt: "Improve my core strength and desk posture",
        preferencesOverride: {
          minutesPerDay: 30,
          setup: "gym",
        },
        completedPathwayTitles: ["7-Day Hydration Reset", "Sleep Anchor 101"],
      },
    },
    {
      provider,
      loadUserPreferences: async (uid) => {
        assert.equal(uid, "user-42");
        return {
          experienceLevel: "intermediate",
          minutesPerDay: 15,
          setup: "home",
          preferredReminderTime: "07:00",
        };
      },
    },
  );

  assert.equal(result.provider, "gemini");
  assert.equal(result.repaired, false);
  assert.deepEqual(roadmapSchema.parse(result.roadmap), validRoadmap);
  assert.equal(capturedCalls.length, 1);

  const { goal, options } = capturedCalls[0];
  assert.match(goal, /Experience level: intermediate/);
  assert.match(goal, /Available time per day: 30 minutes/);
  assert.match(goal, /Environment \/ setup: gym/);
  assert.match(goal, /Preferred reminder time: 07:00/);
  assert.match(goal, /7-Day Hydration Reset; Sleep Anchor 101/);
  assert.equal(options.responseMimeType, "application/json");
  assert.equal(options.temperature, 0.2);
  assert.match(options.systemPrompt, /non-medical/i);
});

test("extracts valid JSON wrapped in markdown code fences", async () => {
  const validRoadmap = createValidRoadmap();
  const provider = {
    name: "gemini",
    async generatePathway() {
      return `\`\`\`json\n${JSON.stringify(validRoadmap, null, 2)}\n\`\`\``;
    },
  };

  const result = await handleGenerateRoadmapRequest(
    {
      auth: { uid: "user-fence" },
      data: { prompt: "Start a gentle evening stretching habit" },
    },
    { provider, loadUserPreferences: async () => null },
  );

  assert.equal(result.repaired, false);
  assert.equal(result.roadmap.id, validRoadmap.id);
});

test("retries once with a repair prompt when the first response is malformed JSON", async () => {
  const validRoadmap = createValidRoadmap();
  const promptsSeen = [];
  const responses = [
    "{ broken json without closing brace",
    JSON.stringify(validRoadmap),
  ];

  const provider = {
    name: "gemini",
    async generatePathway(prompt) {
      promptsSeen.push(prompt);
      return responses.shift();
    },
  };

  const result = await handleGenerateRoadmapRequest(
    {
      auth: { uid: "user-repair-json" },
      data: { prompt: "Build a consistent reading and sleep wind-down routine" },
    },
    { provider, loadUserPreferences: async () => null },
  );

  assert.equal(promptsSeen.length, 2);
  assert.match(promptsSeen[1], /Malformed JSON/);
  assert.match(promptsSeen[1], /broken json without closing brace/);
  assert.equal(result.repaired, true);
  assert.equal(result.roadmap.title, validRoadmap.title);
});

test("retries once with a repair prompt when first JSON fails roadmapSchema validation", async () => {
  const validRoadmap = createValidRoadmap();
  const invalidSchemaRoadmap = createValidRoadmap({
    category: "invalid-category",
    unexpectedField: true,
  });
  const promptsSeen = [];
  const responses = [
    JSON.stringify(invalidSchemaRoadmap),
    JSON.stringify(validRoadmap),
  ];

  const provider = {
    name: "gemini",
    async generatePathway(prompt) {
      promptsSeen.push(prompt);
      return responses.shift();
    },
  };

  const result = await handleGenerateRoadmapRequest(
    {
      auth: { uid: "user-repair-schema" },
      data: { prompt: "Daily 15-minute posture reset for desk work" },
    },
    { provider, loadUserPreferences: async () => null },
  );

  assert.equal(promptsSeen.length, 2);
  assert.match(promptsSeen[1], /category/);
  assert.equal(result.repaired, true);
  assert.equal(result.roadmap.category, "fitness");
});

test("fails cleanly with fallbackSuggested when both initial and repair responses fail", async () => {
  let attempts = 0;
  const provider = {
    name: "gemini",
    async generatePathway() {
      attempts += 1;
      return JSON.stringify({ title: "Incomplete roadmap" });
    },
  };

  await assert.rejects(
    () =>
      handleGenerateRoadmapRequest(
        {
          auth: { uid: "user-fail-both" },
          data: { prompt: "Build a daily hydration habit" },
        },
        { provider, loadUserPreferences: async () => null },
      ),
    (error) => {
      assertHttpsError(error, "internal");
      assert.equal(error.details?.code, "INVALID_ROADMAP_OUTPUT");
      assert.equal(error.details?.fallbackSuggested, true);
      return true;
    },
  );
  assert.equal(attempts, 2);
});

test("maps provider errors cleanly to HttpsError codes with fallback hints", async () => {
  const cases = [
    {
      error: new ProviderError("rate_limit", "HTTP 429", { statusCode: 429 }),
      expectedCode: "resource-exhausted",
      fallback: true,
    },
    {
      error: new ProviderError("timeout", "Timed out"),
      expectedCode: "deadline-exceeded",
      fallback: true,
    },
    {
      error: new ProviderError("upstream", "HTTP 503", { statusCode: 503 }),
      expectedCode: "unavailable",
      fallback: true,
    },
    {
      error: new ProviderError("config", "Missing key"),
      expectedCode: "failed-precondition",
      fallback: true,
    },
    {
      error: new ProviderError("blocked", "Blocked"),
      expectedCode: "invalid-argument",
      fallback: false,
    },
  ];

  for (const testCase of cases) {
    const provider = {
      name: "gemini",
      async generatePathway() {
        throw testCase.error;
      },
    };

    await assert.rejects(
      () =>
        handleGenerateRoadmapRequest(
          {
            auth: { uid: "user-err" },
            data: { prompt: "Build a 15-minute morning stretch routine" },
          },
          { provider, loadUserPreferences: async () => null },
        ),
      (error) => {
        assertHttpsError(error, testCase.expectedCode);
        assert.equal(error.details?.fallbackSuggested, testCase.fallback);
        return true;
      },
    );
  }
});

test("createLLMProvider selects GeminiProvider by default and OpenAICompatibleProvider for openai", () => {
  const defaultProvider = createLLMProvider({ env: {} });
  assert.ok(defaultProvider instanceof GeminiProvider);
  assert.equal(defaultProvider.name, "gemini");

  const geminiProvider = createLLMProvider({
    env: { LLM_PROVIDER: "gemini", GEMINI_MODEL: "gemini-1.5-flash" },
  });
  assert.ok(geminiProvider instanceof GeminiProvider);

  const openaiProvider = createLLMProvider({
    env: { LLM_PROVIDER: "openai" },
  });
  assert.ok(openaiProvider instanceof OpenAICompatibleProvider);
  assert.equal(openaiProvider.name, "openai");

  assert.throws(
    () => createLLMProvider({ env: { LLM_PROVIDER: "unknown-llm" } }),
    (error) => error instanceof ProviderError && error.kind === "config",
  );
});

test("GeminiProvider sends x-goog-api-key header, uses configured model, and redacts secrets on error", async () => {
  const requests = [];
  const fakeSecret = "test-secret-gemini-key-999";
  const validText = JSON.stringify(createValidRoadmap());

  const provider = new GeminiProvider({
    env: { GEMINI_MODEL: "gemini-1.5-flash-8b" },
    secretParam: { value: () => fakeSecret },
    fetchImpl: async (url, init) => {
      requests.push({ url, init });
      return mockJsonResponse(200, {
        candidates: [{ content: { parts: [{ text: validText }] } }],
      });
    },
  });

  const output = await provider.generatePathway("Morning stretch", {
    systemPrompt: "Return strict JSON",
    temperature: 0.2,
    responseMimeType: "application/json",
  });

  assert.equal(output, validText);
  assert.equal(requests.length, 1);
  assert.match(
    requests[0].url,
    /\/models\/gemini-1\.5-flash-8b:generateContent$/,
  );
  assert.equal(requests[0].url.includes(fakeSecret), false);
  assert.equal(requests[0].init.headers["x-goog-api-key"], fakeSecret);

  const sentBody = JSON.parse(requests[0].init.body);
  assert.equal(sentBody.generationConfig.responseMimeType, "application/json");
  assert.equal(sentBody.generationConfig.temperature, 0.2);
  assert.equal(sentBody.systemInstruction.parts[0].text, "Return strict JSON");

  const leakyErrorProvider = new GeminiProvider({
    secretParam: { value: () => fakeSecret },
    fetchImpl: async () =>
      mockJsonResponse(500, `Upstream failure echoing ${fakeSecret}`),
  });

  await assert.rejects(
    () => leakyErrorProvider.generatePathway("Morning stretch"),
    (error) => {
      assert.ok(error instanceof ProviderError);
      assert.equal(error.kind, "upstream");
      assert.equal(error.message.includes(fakeSecret), false);
      assert.match(error.message, /\[REDACTED\]/);
      return true;
    },
  );

  const blockedProvider = new GeminiProvider({
    secretParam: { value: () => fakeSecret },
    fetchImpl: async () =>
      mockJsonResponse(200, {
        promptFeedback: { blockReason: "SAFETY" },
      }),
  });

  await assert.rejects(
    () => blockedProvider.generatePathway("Blocked prompt"),
    (error) => error instanceof ProviderError && error.kind === "blocked",
  );
});

test("OpenAICompatibleProvider calls configured endpoint with Bearer auth and json_object mode", async () => {
  const requests = [];
  const validText = JSON.stringify(createValidRoadmap());

  const provider = new OpenAICompatibleProvider({
    env: {
      OPENAI_API_KEY: "test-openai-key",
      OPENAI_BASE_URL: "https://llm.example.test/v1/",
      OPENAI_MODEL: "custom-fast-model",
    },
    secretParam: {
      value: () => {
        throw new Error("no secret binding");
      },
    },
    fetchImpl: async (url, init) => {
      requests.push({ url, init });
      return mockJsonResponse(200, {
        choices: [{ message: { content: validText } }],
      });
    },
  });

  const output = await provider.generatePathway("Evening wind-down", {
    systemPrompt: "Strict JSON only",
    temperature: 0.2,
    responseMimeType: "application/json",
  });

  assert.equal(output, validText);
  assert.equal(requests.length, 1);
  assert.equal(requests[0].url, "https://llm.example.test/v1/chat/completions");
  assert.equal(requests[0].init.headers.Authorization, "Bearer test-openai-key");

  const sentBody = JSON.parse(requests[0].init.body);
  assert.equal(sentBody.model, "custom-fast-model");
  assert.deepEqual(sentBody.response_format, { type: "json_object" });
  assert.equal(sentBody.messages[0].role, "system");
  assert.equal(sentBody.messages[1].role, "user");
});

test("extractStoredPreferences reads nested and top-level preference fields safely", () => {
  assert.deepEqual(
    extractStoredPreferences({
      preferences: {
        experienceLevel: "advanced",
        minutesPerDay: 45,
        setup: "both",
        preferredReminderTime: "18:30",
      },
    }),
    {
      experienceLevel: "advanced",
      minutesPerDay: 45,
      setup: "both",
      preferredReminderTime: "18:30",
    },
  );

  assert.deepEqual(
    extractStoredPreferences({
      experienceLevel: "beginner",
      minutesPerDay: 20,
      unrelatedField: "ignored",
    }),
    {
      experienceLevel: "beginner",
      minutesPerDay: 20,
    },
  );

  assert.equal(
    extractStoredPreferences({ minutesPerDay: -50 }),
    null,
  );
});

test("generateRoadmap is exported from the functions entrypoint", () => {
  assert.equal(typeof generateRoadmap, "function");
});
