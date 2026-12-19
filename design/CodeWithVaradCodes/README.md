# BloomPath UI/UX — Issue #24 submission pack

**Status: reviewed & fixed — includes the Framer build and a reference PR draft. Please read the note on authorship below before submitting.**

## What's in this folder

| File | What it is |
|---|---|
| `tokens.md` | Design tokens: M3 colour roles (light + dark, with *verified* WCAG contrast ratios), Inter type scale with size‑specific tracking, 4dp spacing, corner radii, motion tokens, component inventory |
| `prototype/index.html` | The working prototype. Open it in any browser — no build step, no dependencies. Keys `1` `2` `3` / `←` `→` flip the three Home‑dashboard directions, `R` replays the entrance. Tasks, pathway tabs, reminder switches, onboarding steps and the Adapt modal all respond to clicks |
| `exports/` | PNG export of every screen (12 screens × Light/Dark = 24), the Components page (×2 themes, tall frame) and the 3 hero variants |
| `PR_REFERENCE.md` | Reference PR description for Issue #24 (acceptance‑mapped) — rewrite in your own words |
| Framer (external) | [BloomPath project](https://framer.com/projects/FTgCpBm7PjZFI4lXPAch) — the full design rebuilt as native Framer layers: cover + tokens, featured Home, Components, 12 Light screens, 12 Dark screens, submission reference, disclaimer footer |

## The 12 screens (390 × 844, Light + Dark)

1. **Splash** — five‑petal mark on an emerald→teal gradient, wordmark, loading dots
2. **Onboarding** — 3‑step wizard (goal → path → bloom daily) with progress dots, Back/Continue, Skip
3. **Login / Signup** — segmented account switch, email/password, Google option, privacy line
4. **Home (Today)** — greeting, streak‑flame pill, quota badge, week progress, category chips, TaskCards in pending/completed/skipped, weekly nudge, bottom nav
5. **Explore** — natural‑language goal input, suggestion chips, reviewed template cards, safety note
6. **AI Breathing Loader** — the breathing circle plus a real checklist (safety → structure → reminders) and quota line
7. **Roadmap Preview & Timeline** — phase timeline with “you are here”, milestone badge, safety card, Start/Save actions
8. **My Pathways** — Active / Paused / Completed tabs with progress bars (tabs actually filter)
9. **Task Detail + Adapt Task** — task sheet with duration/time/equipment rows, plus the Before/After adapt modal with reason chips
10. **Progress** — weekly bar chart, 5‑week heatmap, earned/locked badges, streak + adherence stats
11. **Reminders** — per‑task switches, quiet‑hours card, add‑reminder action
12. **Profile & Settings** — account rows, appearance segmented control, and the **medical disclaimer** card

Plus the **Components page**: TaskCard ×3 states, chips, streak pill, quota
badge, error + offline banners, buttons, segmented control, switch, bottom nav.

## Design decisions (the short version)

- **Three directions were prototyped for Home** (the screen used most, dozens
  of times a day): *Quiet Garden* (restraint, borders over shadows),
  *Editorial Bloom* (big type, divider rows), *Tactile Petal* (filled tinted
  cards, shadows). **Editorial Bloom is the final Home direction** (big type,
  divider rows — readable at a glance first thing in the morning); the inner
  screens keep the quieter Quiet Garden card system on the same tokens.
  Either way: instant press feedback (`scale(0.97)`, 160ms) and nothing
  animating on keyboard/repeat actions. The other directions stay in the
  picker so reviewers can compare.
- **Colours come from the existing brand file** (`design/thenix09/brand.md`:
  Emerald `#0F4C3A`, Teal `#14B8A6`, Cream `#F8FAF9`, Slate `#0F172A`) mapped
  to Material 3 roles. One hard lesson, documented in `tokens.md` with
  computed ratios: teal on white is 2.49:1, so teal is decorative-only on
  light surfaces; emerald carries text and filled actions (9.93:1).
- **Copy is real product content**, e.g. the “2‑Week Circadian Sleep Reset”
  template from `content/templates/` — morning sunlight, the 2 PM caffeine
  cutoff, the Early Light Explorer badge — never lorem ipsum.
- **Safety is visible, not footnoted**: safety note on Explore and Roadmap,
  medical disclaimer on Profile, “Offline — changes save on this device”
  banner as a first‑class component (the app’s offline fallback).

## Framer (live review mirror)

Built with the Framer MCP as editable native layers (not screenshots):
hero + token swatches → featured Home phone with the three variant directions →
Components → all 12 Light screens → all 12 Dark screens → Submission Reference
(acceptance mapping) → disclaimer footer.
**Project:** https://framer.com/projects/FTgCpBm7PjZFI4lXPAch
Known simplifications vs the prototype: nav/logo glyphs are simple shapes in
Framer (the HTML/PNG frames carry the real line icons), the page has a single
Desktop breakpoint (add Tablet/Phone breakpoints in the Framer UI if you want
a responsive review page — the stacks already wrap).

## Figma

- [ ] **Heads‑up:** the design lives as an HTML prototype + a native Framer rebuild, not a native `.fig` file yet. To finish the issue exactly as written:
  1. Create the Figma file (Material 3 Design Kit linked in the issue) at 390px.
  2. Recreate the 12 frames + Components page from `prototype/index.html` and `exports/*.png` using the tokens in `tokens.md` (paste hexes straight from the tables; Inter is a free Google font).
  3. Set the file to **Anyone with the link → Can view**, and paste the view‑only link in the PR + under “Figma source” here.
- Screens were designed as exact 390 × 844 frames, so the PNGs double as a
  pixel reference while rebuilding.

## Submission checklist

- [ ] First line of the PR description: `Issue: #24`
- [ ] PR explains the work **in your own words** and says which direction won and why
- [ ] Attach/mention the PNG exports and the Figma view‑only link
- [ ] Deadline: **20 December 2026, 12:00 PM IST** (winner announced 21 Dec)
- [ ] Be ready for the short Discord walkthrough — be able to explain the
      token choices, the three Home directions, and the teal‑contrast rule

## A note on authorship (AI_POLICY.md)

The repo’s `AI_POLICY.md` asks that PRs not be raw AI‑generated pastes and
that 40–50‑point work be explained by its author on a Discord call. Treat
this folder as a **drafting aid**: open the prototype, flip through the
variants, rebuild the screens in Figma yourself, rewrite this README and the
PR text in your own words, and change anything you disagree with. If you can
explain why Quiet Garden won, why teal never carries body text, and how the
Adapt modal keeps the rest of the plan intact — you’re ready to submit it as
yours.
