# BloomPath — Design Tokens (Issue #24)

Source of truth for the Figma file and the future Flutter `AppTheme`.
Colours grow out of the existing brand palette in `design/thenix09/brand.md`
(Emerald `#0F4C3A`, Teal `#14B8A6`, Cream `#F8FAF9`, Slate `#0F172A`, Inter)
mapped onto Material 3 colour roles, seeded from the app's current
`ColorScheme.fromSeed(seedColor: 0xFF2E7D32)` in
`apps/mobile/lib/core/app_theme.dart`.

## Colour roles

### Light

| Role | Hex | Used for |
|---|---|---|
| `primary` | `#0F4C3A` | Filled buttons, active indicators, progress |
| `onPrimary` | `#FFFFFF` | Text/icons on `primary` |
| `primaryContainer` | `#CDEEE3` | Selected nav pill, quota badge, completed states |
| `onPrimaryContainer` | `#07301F` | Text on `primaryContainer` |
| `secondary` | `#0E7C6E` | Icons, eyebrows, links |
| `secondaryContainer` | `#D3F0E8` | Selected chips, tonal buttons |
| `onSecondaryContainer` | `#043F38` | Text on `secondaryContainer` |
| `background` | `#F8FAF9` | Cream screen background |
| `surface` | `#FFFFFF` | Cards, sheets, fields |
| `surfaceVariant` | `#EEF5F1` | Soft fills, muted cards |
| `onSurface` | `#0F172A` | Primary text (slate) |
| `onSurfaceVariant` | `#4B5A52` | Secondary text |
| `outline` | `#C9D8D0` | Hairline borders, dividers |
| `outlineVariant` | `#DCE8E1` | Faint card borders (Quiet Garden) |
| `error` | `#B3261E` | Error text/icons |
| `errorContainer` | `#F9DEDC` | Error banner fill |
| `onErrorContainer` | `#410E0B` | Text on `errorContainer` |
| `amberContainer` (custom) | `#FDEEDA` | Offline banner, streak pill |
| `onAmberContainer` (custom) | `#5B3A05` | Text on amber fills |

### Dark

| Role | Hex | Used for |
|---|---|---|
| `primary` | `#8FE6CD` | Filled buttons, active indicators (light mint on dark) |
| `onPrimary` | `#04382A` | Text/icons on `primary` |
| `primaryContainer` | `#155E4A` | Selected nav pill, quota badge |
| `onPrimaryContainer` | `#C9F5E6` | Text on `primaryContainer` |
| `secondary` | `#7FD8CF` | Icons, eyebrows |
| `secondaryContainer` | `#14544E` | Selected chips, tonal buttons |
| `onSecondaryContainer` | `#C7F7EF` | Text on `secondaryContainer` |
| `background` | `#0A1512` | Screen background |
| `surface` | `#13211B` | Cards, sheets, fields |
| `surfaceVariant` | `#1A2C24` | Soft fills |
| `onSurface` | `#E9F4EE` | Primary text |
| `onSurfaceVariant` | `#B7CBC0` | Secondary text |
| `outline` | `#2C4438` | Hairlines |
| `errorContainer` | `#5F2C21` | Error banner fill |
| `onErrorContainer` | `#FFD9CB` | Text on `errorContainer` |
| `amberContainer` (custom) | `#4A3410` | Offline banner, streak pill (dark) |
| `onAmberContainer` (custom) | `#FFE2AD` | Text on amber fills |

### Verified contrast (WCAG 2.x, computed — not estimated)

| Pair | Ratio | Verdict |
|---|---|---|
| Light `onSurface` on `background` | 17.03 : 1 | AAA |
| Light white on `primary` (buttons) | 9.93 : 1 | AAA |
| Light `onSurfaceVariant` on `background` | 6.95 : 1 | AA |
| Light `onPrimaryContainer` on `primaryContainer` | 11.67 : 1 | AAA |
| Light `onErrorContainer` pair (error on errorContainer) | 5.14 : 1 | AA |
| Light `onAmberContainer` on amberContainer | 8.97 : 1 | AAA |
| Dark `onSurface` on `background` | 16.51 : 1 | AAA |
| Dark `primary` on `background` | 12.73 : 1 | AAA |
| Dark slate `#04211C` on brand teal `#14B8A6` | 6.81 : 1 | AA |

> **Rule learned from the numbers:** brand teal `#14B8A6` on white is only
> 2.49 : 1 — never use it for text or small icons on light surfaces. Teal is
> for large graphics (the breathing loader, petal mark, chart accents) or
> with dark text on top. Emerald `#0F4C3A` carries all light‑theme text and
> filled actions instead.

## Typography — Inter (brand font), size‑specific tracking

Tracking tightens as size grows, loosens slightly for small text — never one
value for all sizes. Leading does the inverse (tight on display, loose on body).

| Style | Size / Line‑height | Weight | Tracking | Used for |
|---|---|---|---|---|---|
| Display | 32 / 38 | 650 | −0.02em | Splash wordmark, screen headlines |
| Headline | 24 / 31 | 650 | −0.015em | Screen titles |
| Title | 17–20 / 24 | 650 | −0.01em | Card/task titles, sheet titles |
| Body | 15–16 / 23 | 400–550 | 0 | Descriptions, fields |
| Body small | 14 / 20 | 400 | 0 | Secondary copy, banners |
| Label | 12–13 / 16 | 650–700 | +0.04em (eyebrows uppercase) | Chips, pills, eyebrows |

Respect the platform text‑size setting in Flutter (`textScaler`); never lock
text to fixed heights — screens must survive 200% accessibility text.

## Spacing — 4dp grid

| Token | Value | Where |
|---|---|---|
| `space-1` | 4 | Icon‑to‑label nudges |
| `space-2` | 8 | Chip gaps, tight stacks |
| `space-3` | 12 | Card‑to‑card gaps, meta chips |
| `space-4` | 16 | Card padding, section gaps |
| `space-5` | 20 | Screen side padding |
| `space-6` | 24 | Major section breaks |
| `space-8` | 32 | Hero breathing room (splash/loader) |

Screens are **390 × 844** frames with 20dp side padding. Buttons, segmented
controls, nav items and task rows meet the **48dp** minimum touch target;
visual chips are 36–44px tall and get expanded 48dp tap targets in Flutter
via tap‑target padding, so the *hit area* — not the painted chip — is what
meets the minimum.

## Corner radii (Material 3 shapes)

| Token | Value | Where |
|---|---|---|
| `radius-xs` | 4 | Heatmap cells, progress ends |
| `radius-sm` | 8 | Bars, small tiles |
| `radius-md` | 12 | Images, inset tiles |
| `radius-lg` | 16–20 | Cards (`radius-card: 20`), fields (16) |
| `radius-xl` | 28 | Bottom sheets (top corners), dialogs (24–28) |
| `radius-full` | 999 | Buttons, chips, pills, nav indicator, switches |

## Elevation & borders — Quiet Garden system, Editorial Home

Inner screens: **1px `outlineVariant` border, no shadow** (calm, prints
cleanly, no muddy grey-on-dark shadows). Sheets/dialogs: one soft shadow only.
Dark theme relies on surface lightness steps (`background #0A1512` →
`surface #13211B` → `surfaceVariant #1A2C24`), never shadows.

**Home (final direction: Editorial Bloom)** is the deliberate exception:
no cards — large tight greeting type, hairline divider rows, numbered tasks.
Same colour/type/spacing tokens, different density, so Home reads at a
glance in a tired early‑morning moment while detail screens stay quiet.

## Motion tokens

| Token | Value | Where |
|---|---|---|
| `ease-out` | `cubic-bezier(0.23, 1, 0.32, 1)` | Entrances, hovers, state changes — never `ease-in` |
| `ease-drawer` | `cubic-bezier(0.32, 0.72, 0, 1)` | Bottom sheets (300ms) |
| `dur-press` | 100–160ms | Press feedback: `scale(0.97)` on buttons/cards/switches |
| `dur-ui` | 150–250ms | Chips, toggles, modal fade+scale (from 0.95, never 0) |
| `dur-sheet` | 300ms | Task detail sheet, adapt modal |
| `breathe` | 4s ease‑in‑out alternate, scale 0.82→1.08 | AI loader only (rare, one‑time surface) |

Frequency rule: anything tapped 100+ times/day (task check‑off, variant/nav
switching, keyboard actions) gets **no animation** — instant response.
Reduced motion: replace slides/scales with short opacity fades; breathing
circle becomes static; keep colour/opacity state cues.

## Components inventory (matches the Components page)

- **TaskCard** — pending (outline circle), completed (filled emerald +
  check, title strikes through muted), skipped (muted surface, ✕, reason chip)
- **Category chips** — unselected outline / selected `secondaryContainer`
- **Streak flame pill** — amberContainer, flame icon + “6‑day streak”
- **Quota badge** — `primaryContainer`, “1 of 3 done today” / roadmap quota
- **Banners** — error (`errorContainer`, Retry action), offline
  (amberContainer, “saves on this device”), info/safety (surfaceVariant)
- **Bottom navigation** — 5 destinations (Today, Explore, Pathways,
  Progress, Profile), translucent blurred bar, tonal pill behind the
  active icon, specific labels (not generic “Home”)
- **Segmented control** — Active/Paused/Completed, Login/Signup, appearance
- **Switch** — reminder toggles, 52×32 with sliding thumb
- **Sheets & modal** — Task Detail sheet; Adapt Task before/after modal with
  reason chips (No time / Too early / Bad weather)

## Flutter mapping

These tokens map 1:1 onto the existing `ColorScheme.fromSeed` in
`app_theme.dart`: replace the seed‑only scheme with explicit roles above
(or generate tonal palettes from seed `#0F4C3A` and override the roles
listed here). Text styles map to M3 `TextTheme` slots (display/headline/
title/body/label) with the tracking values above via `letterSpacing`.

## Data‑driven copy & worst‑case rules

The frames above are designed at demo‑data sizes; the app must survive real data:

- **Content scrolls, frames don’t clip.** In Flutter these screens are
  `ListView`/`SingleChildScrollView` bodies — the 844px frames are a design
  reference, not a fixed height. At 200% accessibility text, bottom content
  must remain reachable, never clipped behind the nav bar.
- **Long text:** task/goal titles wrap (text columns get `min-width: 0`);
  emails and other unbreakable strings get `overflowWrap: anywhere` where
  they must show in full (Profile), middle‑truncation only where items differ
  at the end (file names, paths).
- **Counts & dates:** use `intl` — `Intl.NumberFormat` for thousands
  separators, `Intl.PluralRules` so “1 task done” never reads “1 tasks done”,
  tabular figures where numbers update live (streaks, adherence %) so columns
  don’t jitter.
- **Empty states are designed components**, not afterthoughts: Home with no
  tasks today, Reminders with everything off, Pathways with nothing active
  (see Components page) — plus error (retry) and offline (save‑locally) banners.
- **Initials:** derive avatar initials from grapheme clusters
  (`Intl.Segmenter`), first + last word, with an icon fallback — never
  `charAt(0)`, which breaks on emoji‑first and CJK names.
- **RTL:** chevrons and trailing actions flip automatically under
  `Directionality`; don’t hard‑code left/right padding for them (`start`/`end` only).
