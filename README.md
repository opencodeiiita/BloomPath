# BloomPath

[![CI](https://github.com/opencodeiiita/BloomPath/actions/workflows/ci.yml/badge.svg)](https://github.com/opencodeiiita/BloomPath/actions/workflows/ci.yml)

> Turn personal health and lifestyle goals into structured, trackable daily roadmaps.

**OpenCode '26** · GeekHaven, IIIT Allahabad (App Development Wing)  
**Event dates:** 13 Dec 2026 – 17 Jan 2027  
**Live Demo:** [Click here to explore BloomPath](https://bloompath-303cd.web.app)

---

## What is BloomPath?

Most AI wellness tools just dump a wall of text and leave you on your own. **BloomPath** actually turns natural-language goals — like *"fix my 3 AM sleep schedule"*, *"start working out at home with no gear"*, or *"build an acne-safe skincare routine"* — into a structured plan you can follow day by day.

Here is the basic flow:

1. You describe a goal in plain English (or pick one of our reviewed templates).
2. A Firebase Cloud Function checks safety guardrails and asks Gemini 1.5 Flash for a strict JSON roadmap (phases, tasks, durations, milestones, and safety notes).
3. The app saves the roadmap to Firestore, schedules local reminders on Android, and tracks your daily check-offs and streaks.
4. If something doesn't fit real life (*"this workout is too hard"*, *"I don't have dumbbells"*, *"I missed 3 days"*), you can tweak just that task or shift your schedule without throwing away the whole plan.

> **Disclaimer:** BloomPath is a personal habit and self-care planner, not a medical app. It does not diagnose conditions or replace advice from a doctor.

---

## Try it locally in Chrome (no API keys needed)

We keep BloomPath running on **Flutter Web (Chrome)** from Day 1 so contributors on 8 GB laptops don't have to fight with heavy Android emulators. Most issues work completely offline using **Mock Mode** (`USE_MOCK_AI=true`).

```bash
git clone https://github.com/opencodeiiita/BloomPath.git
cd BloomPath/apps/mobile
flutter pub get
flutter run -d chrome --dart-define=USE_MOCK_AI=true
```

**Tip:** Open Chrome DevTools (`F12` → Toggle Device Toolbar) and set the viewport to **390 × 844** while building UI so it looks right on phones too.

For backend/emulator setup or testing Android notifications on a real phone, read **[INSTALLATION.md](INSTALLATION.md)**.

---

## Tech stack

- **App:** Flutter 3.x, Dart 3.x, Material 3, Riverpod
- **Backend:** Firebase Cloud Functions (Node.js 20, TypeScript), Zod
- **Auth & DB:** Firebase Auth, Cloud Firestore (with offline cache)
- **AI:** Google Gemini 1.5 Flash (behind a swappable `LLMProvider` interface)
- **Extras:** `flutter_local_notifications` (Android/iOS, guarded with `kIsWeb` on Chrome), `fl_chart`, `confetti`
- **CI:** GitHub Actions

---

## Repo layout

```text
BloomPath/
├── apps/mobile/          # Flutter app (runs in Chrome & Android)
├── backend/functions/    # Firebase Cloud Functions + Zod schemas + Gemini proxy
├── content/templates/    # Reviewed JSON wellness roadmaps (1 file per plan)
├── CONTRIBUTORS/         # Contributor onboarding by phase
│   ├── DEC/              # December Phase contributors
│   ├── JAN/              # January Phase contributors
│   └── README.md         # Contributors Guild instructions
├── design/               # Logo, app icon, and Figma links
├── docs/                 # Wellness guides, setup notes, security audits
├── schemas/              # Draft-07 JSON schemas
├── scripts/              # Template validator and helper scripts
└── .github/              # CI workflows, PR/issue templates, CODEOWNERS
```

---

## How to contribute

Read the [Contributors Guild Guide](CONTRIBUTORS/README.md) for onboarding instructions and phase-specific contribution details.

1. Check **[CONTRIBUTING.md](CONTRIBUTING.md)** and **[INSTALLATION.md](INSTALLATION.md)** first.
2. Read **[AI_POLICY.md](AI_POLICY.md)** and **[SECURITY.md](SECURITY.md)** before opening a PR.
3. Put `Issue: #<number>` on the **very first line** of your PR description so the OpenCode bot counts your points.
4. Stuck on something? Ask in the **`#bloompath`** channel on the OpenCode Discord (please don't DM mentors).

---

## License

Code is under the **[MIT License](LICENSE)**. Icons, illustrations, and third-party assets follow [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).
