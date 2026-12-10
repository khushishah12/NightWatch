---
name: "NightWatch"
description: "A calm, trustworthy, high-contrast mobile design system for smartphone-based elderly safety and family welfare monitoring."
---

## Overview

NightWatch is a smartphone-only elderly safety and welfare monitoring platform connecting older adults living alone with their family caregivers inside a single, role-aware Android mobile application.

The visual language is **calm, protective, human, and dependable**—balancing warm off-white surfaces and crisp white cards with deep navy anchors and soft teal accents. It deliberately avoids sterile hospital aesthetics, alarmist red-heavy dashboards, and complex medical telemetry. For elderly users, the interface prioritizes maximum legibility, large tap targets, and reassuring plain language. For family members, it provides structured clarity, timeline transparency, and calm situational awareness.

## Colors

NightWatch preserves the brand's exact core palette while pairing every fill with contrast-compliant foreground and container tones derived from tonal spreads. Semantic colors (success, warning, critical) are reserved strictly for safety and monitoring states—never used decoratively.

- **Primary (`#19324D`):** Deep navy blue for primary actions, headers, and trustworthy anchors.
- **Secondary (`#4C9A91`):** Soft teal for supportive accents, navigation highlights, and family connection cues.
- **Background (`#F7F8F6`):** Warm off-white canvas that reduces glare and feels domestic rather than clinical.
- **Cards (`#FFFFFF`):** Crisp white elevated surfaces for clear content grouping.
- **Status Roles:** Soft green (`#3C9B72`) for active/okay states, warm amber (`#E8A23A`) for attention needed, and muted red (`#D9534F`) for urgent SOS or critical alerts.

```yaml
colors:
  primary: "#19324D"
  on-primary: "#FFFFFF"
  primary-container: "#EAF1FF"
  on-primary-container: "#001D37"
  secondary: "#4C9A91"
  on-secondary: "#00201D"
  secondary-action: "#0E6A62"
  on-secondary-action: "#FFFFFF"
  secondary-container: "#E3F3F1"
  on-secondary-container: "#003733"
  surface: "#F7F8F6"
  on-surface: "#24313D"
  surface-card: "#FFFFFF"
  on-surface-card: "#24313D"
  surface-container: "#EEF1F0"
  on-surface-variant: "#58626B"
  muted-grey: "#78838C"
  outline: "#CBD2D6"
  outline-variant: "#E2E6E8"
  success: "#3C9B72"
  on-success: "#002113"
  success-action: "#006C49"
  on-success-action: "#FFFFFF"
  success-container: "#E6F4EE"
  on-success-container: "#003824"
  warning: "#E8A23A"
  on-warning: "#2A1800"
  warning-container: "#FDF3E3"
  on-warning-container: "#462B00"
  critical: "#D9534F"
  on-critical: "#390004"
  critical-action: "#AC3231"
  on-critical-action: "#FFFFFF"
  critical-container: "#FDECEC"
  on-critical-container: "#68000B"
```

## Typography

NightWatch uses **Inter** across both `headline` and `body` roles for its open counters, generous x-height, and crisp legibility on Android screens. **JetBrains Mono** is reserved for tabular timestamps, countdowns, and connection codes. Elderly-facing screens use `headline-lg-mobile`, `title-lg`, and `body-lg` (18px) as comfortable minimum sizes, while family dashboards pair `title-md` and `body-md` (16px) with clear typographic hierarchy.

```yaml
typography:
  display-lg:
    fontFamily: "Inter"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Inter"
    fontSize: 30px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Inter"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Inter"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Inter"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Inter"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Inter"
    fontSize: 18px
    fontWeight: 400
    lineHeight: 27px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Inter"
    fontSize: 17px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  label-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  mono-md:
    fontFamily: "JetBrains Mono"
    fontSize: 15px
    fontWeight: 500
    lineHeight: 22px
    letterSpacing: 0px
```

## Layout & Spacing

Designed Android-first for a `390px` mobile viewport on an **8px base spacing grid** (with a `4px` half-step for tight icon-label pairs). Page margins are `20px` (`gutter-lg`), card internal padding is `20px`, and vertical section rhythm uses `16px` to `24px` gaps. Interactive touch targets—especially on elderly-facing screens—maintain a minimum height of `52px` to `64px` so every primary action is effortless to tap.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 20px
  gutter-xl: 24px
  section: 32px
  page-margin: 20px
```

## Elevation & Depth

Hierarchy relies on tonal contrast between the warm off-white `surface` (`#F7F8F6`) and crisp white `surface-card` (`#FFFFFF`) cards, reinforced by subtle `1px` `outline-variant` borders and ultra-soft ambient shadows (`0 2px 8px rgba(25, 50, 77, 0.05)`). Heavy drop shadows, glassmorphism, backdrop blurs, and neon glows are strictly avoided.

## Shapes

Generous, friendly corner radii soften the interface and make cards and buttons feel approachable and tactile. Cards use `16px` (`lg`), primary action buttons use `14px` (`md`), and status pills or avatars use `9999px` (`full`).

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 14px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion is calm, predictable, and understated—never playful or distracting. Button presses and state toggles respond in `120ms`, while screen transitions and modal sheets settle in `220ms` with gentle deceleration. There are no continuous pulsing animations, bouncing badges, or decorative loops.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 160ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Warm, calm, reassuring, and plain-spoken. Speak directly to the user ("You're all set!", "Just checking in!"). Avoid clinical or hospital language ("telemetry", "patient", "diagnostic", "confirmed fall") and avoid alarmist phrasing.
- **Capitalisation:** Sentence case for headings, descriptions, and status messages; clear action-oriented phrasing for buttons ("Yes, I'm Okay", "Call My Family", "Mark as Resolved").
- **Terminology:** Always refer to **Elderly Person** / **Loved One** and **Family Member**, **Daily Check-in**, **Welfare Check**, and **Monitoring**. Never imply that smartphone activity patterns are medical measurements.
- **Timestamps & formatting:** Use 12-hour clock with AM/PM (`10:32 PM`, `8:15 AM`) and clear relative cues (`2 mins ago`, `Today at 8:15 AM`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
