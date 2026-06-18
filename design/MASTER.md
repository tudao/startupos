# AI Startup OS — Design System (MASTER)

> **Status:** LOCKED · Direction **#2 "Evidence Engine"** · Reference build: [`prototype-2-evidence.html`](./prototype-2-evidence.html)
> **Parent brand:** [AISHI Lab](../../aishilab/DESIGN_SYSTEM.md) · *AI for scale + pattern, the human for judgment. Empower, not replace.*

This is the **single source of truth** for mocking up any AI Startup OS screen. It is
written for a design agent (Claude) to produce consistent, on-brand, production-quality
mockups without re-deriving decisions. When a screen needs to deviate, write a page
override in `design/pages/<page>.md`; otherwise this file governs.

---

## 0. How to use this guide (read first)

1. **Default stack:** static **HTML + Tailwind (CDN)**, one self-contained file per mockup,
   inline SVG icons. No build step, no React, unless a page override says otherwise.
2. **Always wire the tokens in §3** as Tailwind `theme.extend` + CSS variables (snippet in §12).
   Never hardcode hex values in markup — use the token names.
3. **Obey the one non-negotiable rule (§2): the blue/gold provenance signal.** Every piece of
   machine output is blue; every human decision/approval is gold. This is the product.
4. **Match the reference build's restraint.** Light canvas, hairline borders, soft neutral
   shadows, one accent. If a screen starts to look "hypey," you've drifted — pull back.
5. **Ship against the checklist in §13** before declaring a mockup done.

---

## 1. Product & brand in one screen

| | |
|---|---|
| **Product** | AI Startup OS — a stage-based operating system that diagnoses where a founder's startup is, shows what evidence is missing, names the riskiest assumption, and tells them the next step (and what to avoid). |
| **Audience** | Early-stage SaaS founders. Smart, time-poor, allergic to hype and fluff. |
| **Job** | "Tell me where I really am and the one honest thing to do next — backed by evidence, not vibes." |
| **North star** | Evidence-based founder progress per week. |
| **Personality** | Precise, confident, humane, calm. Never cold, never hype. |
| **Promise** | The AI does the heavy lifting; **you** own every call. |
| **Anti-patterns** | Robot-replaces-founder, neon "AI" gradients, growth-hack hustle aesthetics, dashboards that bury the one number that matters. |

**Voice in one line:** *Confident, plain, warm. Lead with the founder's benefit. Say
empower / sharpen / augment. Never say replace / automate-away / autonomous.*

---

## 2. THE core rule — Blue = machine, Gold = human

This is the brand's signature and a literal trust feature. Apply it everywhere, consistently:

| Origin | Color token | Used for |
|---|---|---|
| **AI / machine** | **AI blue** (`--ai-500`) | AI summaries, AI scores, detected signals, drafts, suggestions, warnings the system raised |
| **Human / founder** | **Human gold** (`--human-500`) | The founder's decisions, approvals, confirmed/verified states, "your call", manual edits, signed-off items |

Rules:
- Every AI-generated block carries a **blue** provenance pill; every human decision carries a **gold** one (see the Provenance Badge, §6).
- Gold is a **signal color, not chrome.** Don't use it for generic buttons, nav, or decoration. Reserve it so it always *means* "a human did/decides this."
- Primary actions and links stay **blue**. Confirmed/validated form states flip to **gold**.
- Never invert the mapping. Blue is never "human"; gold is never "AI."

---

## 3. Design tokens (exact values — copy, don't improvise)

### Color

```
/* Accent — AI blue (the machine) */
--ai-400:#3B8CFF;  --ai-500:#0071E3;  --ai-600:#0058B8;
--bridge-500:#6B6BFF;            /* indigo — logo + scroll/progress bar ONLY */

/* Secondary signal — Human gold (the founder's call) — passes AA on white */
--human-400:#C8923A;  --human-500:#B97E22;  --human-600:#9C6914;

/* Canvas + lines (light-first; cool greys) */
--bg:#FFFFFF;  --bg-2:#FAFAFC;  --bg-3:#F4F5F8;
--surface:#FFFFFF;  --line:#E7E8EE;  --line-2:#D6D8E0;

/* Text */
--text:#15161B;       /* headings + body, 16:1 on white */
--muted:#5B5E6B;      /* secondary/body, ~5:1 */
--faint:#8A8D99;      /* DECORATION ONLY — never body text */

/* Functional */
--success:#1A9E5E;  --warning:#B97E22;  --danger:#D7263D;  --info:#0071E3;

/* Tints (whisper-light surfaces — never saturated blocks) */
--tint-blue:#F1F6FE;  --tint-gold:#FBF4E7;

/* Signature gradient — logo tile + thin progress bar ONLY, never flooded */
--grad:linear-gradient(120deg,#0071E3,#6B6BFF);
```

### Typography

- **UI/body + display:** `Inter` (weights 400/500/600/700/800).
- **Technical voice (kickers, metadata, metric labels, code):** `JetBrains Mono` (500),
  uppercase, letter-spacing `.10–.13em`. This is the brand's "data" register.
- **Fallback:** `-apple-system, system-ui, sans-serif`.

| Role | Family | Size (px) | Weight | Tracking | Line-height |
|---|---|---|---|---|---|
| Display / H1 | Inter | clamp 36–56 | 800 | -.03em | 1.04 |
| H2 | Inter | clamp 26–38 | 700 | -.025em | 1.12 |
| H3 / card title | Inter | 18–20 | 600 | -.01em | 1.2 |
| Body | Inter | **16** (14.5 dense UI) | 400–500 | 0 | 1.55 |
| Small / caption | Inter | 13–14 | 500 | 0 | 1.4 |
| Mono kicker / label | JetBrains Mono | 11–13 | 500 | .10–.13em UPPER | 1.3 |
| Metric (big number) | Inter | 28–36 | 800 | -.02em | 1 |

Body text on mobile never below **16px**. Mono is for labels/numbers, never paragraphs.

### Space · radius · elevation · motion

```
/* Spacing scale (px): 4 · 8 · 12 · 16 · 24 · 32 · 48 · 64 · 96 */
/* Radius */            --r:16px;  --r-sm:10px;  --r-lg:20px;  pills/buttons:999px
/* Elevation — soft, neutral, never colored glows */
--sh:0 1px 2px rgba(20,22,30,.04), 0 12px 32px -20px rgba(20,22,30,.18);
--sh-lg:0 2px 4px rgba(20,22,30,.05), 0 24px 56px -24px rgba(20,22,30,.20);
/* Motion */
--ease:cubic-bezier(.22,.61,.36,1);
micro-interactions 150–250ms · view transitions 250–400ms · honor prefers-reduced-motion
```

Hover = deepen shadow + lift `-2px to -4px`, color shift on borders. **Never** scale-transform
clickable cards (causes layout shift). Motion confirms; it never performs. No ambient/looping animation.

---

## 4. App shell & layout

The product is a **cockpit, not a chat box.** Authenticated screens use a persistent shell:

```
┌──────────┬──────────────────────────────────────────────┐
│  SIDEBAR │  TOPBAR: page title · stage chip · search · ⚙ │
│  (240px) ├──────────────────────────────────────────────┤
│          │                                              │
│  logo    │   CONTENT  (max-w 1180px, 24–32px padding,   │
│  ──────  │            12–16px gap grid)                 │
│  nav     │                                              │
│  groups  │   Cockpit / dashboards use a BENTO grid:     │
│          │   12-col, tiles span 4/6/8/12, auto rows,    │
│  ──────  │   14px gap, --bg-2 tiles on white canvas.    │
│  founder │                                              │
└──────────┴──────────────────────────────────────────────┘
```

- **Sidebar:** white/`--bg-2`, hairline right border, nav items 14.5px. Active item = blue text +
  `--tint-blue` pill + 2px blue left rule. Group labels in mono uppercase `--faint`.
- **Topbar:** sticky, translucent white (`backdrop-filter: blur(18px)`), hairline bottom. Always shows
  the current **stage chip** so "where am I" is answered on every screen.
- **Content max-width 1180px.** One consistent container; don't mix widths.
- **Marketing pages** use the centered layout from the reference build (no sidebar), same tokens.
- **Bento tiles:** `--bg-2` fill, `--line` border, `--r`, 18px padding, mono micro-label at top.
  This is the hero pattern that won the direction — use it for any "show the state at a glance" surface.

Breakpoints: design at **1280** (primary), verify **768** (sidebar collapses to icons/drawer) and
**375** (single column, bento tiles stack full-width, topbar condenses).

---

## 5. Iconography

- One stroked SVG set: **Lucide** (or Heroicons-outline). `1.75` stroke, `currentColor`, 24×24 viewBox.
- Sizes: 16 inline, 20 buttons/nav, 22–24 feature/empty-state.
- **Never** emoji or Unicode glyphs as icons. Never mix icon sets.
- Icon-in-tile pattern: 40–48px rounded square, `--tint-blue` bg + `--ai-600` glyph (gold tint for human-signal contexts only).

---

## 6. Component specs

Each component: what it is, key states, and the rule that keeps it on-brand.

### Buttons
- **Primary:** `--ai-500` fill, white text, radius 10px, padding `12×20`, weight 600. Hover `--ai-600` + lift -1px + `--sh`. Loading: spinner + disabled, keep width (reserve space).
- **Secondary/ghost:** white fill, `--line-2` border, `--text`. Hover: border → `--text`.
- **Danger:** `--danger` fill, used only for destructive confirm.
- Min touch target **44×44**. Always `cursor:pointer`. Visible focus ring (2px `--ai-500`, no glow).

### Inputs & forms
- White fill, `--line` border, radius 10px, label above (mono-cap optional), 16px text.
- Focus: 2px `--ai-500` ring. **Validated/confirmed: 2px `--human-500` ring + gold check** (human-confirmed = gold).
- Error: `--danger` border + message directly below the field, never only color.
- Always pair `<label for>` with the input.

### Card
White/`--surface` fill, `--line` border, `--r`, 24px padding, `--sh` on hover + lift -4px (no scale).

### Provenance Badge — THE signature component
A small pill that labels who produced the content. Always present on AI output and human decisions.
```
AI:    bg --tint-blue / text --ai-600   — "AI summary" · "AI score" · "Detected" · "Draft" · "Warning"
Human: bg --tint-gold / text --human-600 — "Your call" · "Verified" · "Approved" · "You decided" · "Verify"
```
Mono, 10–11px, uppercase, `.06em`, padding `2×8`, radius 999px. Pair with a 13px icon when standalone
(blue: sparkle/cpu/clock; gold: check/user).

### Stage tracker (5-stage)
The product's spine: **1 Idea → 2 Customer–Problem Fit → 3 Problem–Solution Fit → 4 Product–Market Fit → 5 Scale.**
- Horizontal stepper or vertical rail. Completed = `--ai-500`; **current = `--bridge-500`** (indigo); upcoming = `--line-2`.
- Always show "Stage N of 5" + the stage name. Stage is driven by evidence, not self-report.
- Mini variant = the bento bar-chart tile in the reference build.

### Confidence meter
Horizontal bar (`--bg-3` track, `--ai-500` fill) + number `/100` + one-word label
(*weak / building / solid / strong*). Caption must say it's **AI-scored from evidence quality, not enthusiasm.**
Carries a blue "AI scored" provenance pill.

### Evidence row & strength ladder
- Row: status icon + label + optional source + provenance pill (right-aligned).
- Status icon: `--success` check = present/strong; `--human-500` alert-circle = missing/needs founder action.
- **Evidence strength ladder** (use as a legend / sort key, weak→strong):
  `Opinion · Intuition · Anecdote · Interview pattern · Behavioral signal · Prototype commitment · Payment/intent · Retention cohort · Repeatable economics`.
  Render strength as a 1–9 dot scale or a labeled chip.

### Riskiest-assumption / warning callout
- Left rule `--human-500` (a human must judge it) + `--tint-gold` bg, `--r-sm`, 11–13px.
- Header mono-cap "Riskiest assumption" or "Warning" + a gold provenance pill (`your call` / `verify`).
- Warnings (premature scaling, weak-evidence/high-confidence, etc.) reuse this pattern with a warning icon.
- Exactly **one** riskiest assumption surfaced at a time. Never a wall of warnings.

### Chat adviser
- AI message: left-aligned, `--bg-2` bubble, blue accent, blue provenance pill, sources/citation chips below.
- Founder message: right-aligned, `--ai-500` or white bubble. Founder approvals inside chat = gold chip.
- Never an empty chat box as the home screen — open on the cockpit, offer chat as one panel.

### Tables / registries (accounts, subscriptions, decisions)
Hairline rows, `--bg-2` header (mono-cap labels), 14.5px cells, zebra optional via `--bg-2`. Right-align numbers.
Provide a real `<table>` for accessibility. Money/metrics in tabular figures.

### Empty states
Icon-in-tile + one-line "what goes here" + a single primary action. Encouraging, never scolding.
("No interviews logged yet. Add your first to start scoring Customer–Problem Fit.")

### Toast / skeleton / modal
- Toast: bottom-right, `--surface`, `--sh-lg`, icon + text, auto-dismiss, success=green / error=danger.
- Skeleton: `--bg-3` blocks, subtle shimmer, **reserve exact final dimensions** (no layout jump).
- Modal: centered, `--r-lg`, `--sh-lg`, dimmed scrim, focus-trap, Esc to close, one primary + one ghost action.

---

## 7. Charts & data viz
- **Trend over time** (MRR, retention, confidence): line/area, `--ai-500`.
- **Stage/segment comparison:** horizontal bars.
- **Evidence mix / funnel:** stacked bar or funnel.
- **Single KPI:** big number + tiny sparkline + delta (green up / red down).
- Use an accessible palette; never rely on color alone (add labels/patterns). Always offer a data-table fallback.
- Library default: lightweight (Chart.js / Recharts) — but mockups can use static SVG.

---

## 8. Screen archetypes (mock any page from these)

For each: its job + the must-have blocks. Compose from §6 components.

| Screen | Job | Key blocks |
|---|---|---|
| **Onboarding diagnosis** | The first run — a founder health check (the 11 questions). | Calm one-question-at-a-time flow, progress rail, plain language, no sidebar. Ends on the diagnosis result. |
| **Diagnosis result** | Answer "where am I + what next" in one view. | Stage tracker, confidence meter, weakest evidence, riskiest assumption, next milestone, "don't do yet" callout, primary CTA into cockpit. |
| **Cockpit (home)** | The daily answer to where/what/weakest/next/avoid. | Bento: stage tile, confidence tile, riskiest-assumption (span-2), evidence summary (span-2), today's focus, daily greeting. |
| **Stage dashboard** | Deep view of current stage + gates. | Stage tracker, stage-specific metrics, evidence gates checklist, what unlocks the next stage. |
| **Evidence repository** | Store/score proof. | Evidence rows grouped by assumption, strength ladder legend, add-evidence action, AI-summary provenance. |
| **Assumption tracker** | Manage hypotheses. | List of assumptions with status (untested/testing/validated/invalidated), risk rank, linked evidence. |
| **Weekly review** | "What you learned" recap. | Small-wins log, confidence delta, evidence added, decisions made, next-week focus. Warm tone. |
| **Decision log** | Durable record of calls. | Table: decision · why · when · evidence basis. Every row gold-tagged (human decided). |
| **SaaS setup checklist** | Operational backbone (domain→billing). | Grouped checklist, status pills, recommended tools, account/subscription registry tables. |
| **AI adviser chat** | Ask anything, sourced. | Chat panel beside a context rail (current stage/assumption), citation chips, propose-memory-update affordance. |

---

## 9. Voice & microcopy
- Confident, plain, warm. Short sentences, active voice. Lead with the founder's benefit.
- Encouraging **and** honest: "You have compliments, not commitment" beats both flattery and scolding.
- Today's-focus over task-dumps. One next step, one thing to avoid.
- Mono kickers for sections/metrics; sentence case for everything human-facing.
- Banned when describing what we do to the founder's work: *replace, automate-away, hands-free, autonomous.*
- No hype stats we can't stand behind. No fearmongering.

---

## 10. Accessibility (non-negotiable)
- WCAG **AA**: 4.5:1 body, 3:1 large/UI. `--faint` is decoration only.
- Visible keyboard focus on every interactive element (2px blue ring). Tab order matches visual order.
- Color never the sole signal — pair with icon/label/text (esp. the blue/gold system and charts).
- `<label for>` on inputs; `alt` on meaningful images; `aria-label` on icon-only buttons.
- Honor `prefers-reduced-motion: reduce` (final state, no transition).
- 44×44 min touch targets; no horizontal scroll at 375px.

---

## 11. Anti-patterns (do NOT ship)
- Gold used as decoration/chrome, or the blue/gold mapping inverted.
- Empty chat box as the home screen.
- A 40-item task list instead of one riskiest assumption + one next step.
- Confidence/stage presented as self-reported instead of evidence-scored.
- Neon gradients, glow orbs, ambient animation, scale-on-hover cards, emoji icons.
- Walls of warnings; burying the one number that matters under chrome.
- Mixed container widths, invisible `border-white/10` borders, `--faint` used as body text.

---

## 12. Copy-paste starter (HTML + Tailwind CDN)

```html
<script src="https://cdn.tailwindcss.com"></script>
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800&family=JetBrains+Mono:wght@500&display=swap" rel="stylesheet">
<script>
tailwind.config = { theme: { extend: {
  colors: {
    ai:{400:'#3B8CFF',500:'#0071E3',600:'#0058B8'}, bridge:'#6B6BFF',
    human:{400:'#C8923A',500:'#B97E22',600:'#9C6914'},
    canvas:'#FFFFFF', surface:'#FFFFFF',
    bg2:'#FAFAFC', bg3:'#F4F5F8', line:'#E7E8EE', line2:'#D6D8E0',
    ink:'#15161B', muted:'#5B5E6B', faint:'#8A8D99',
    success:'#1A9E5E', danger:'#D7263D',
    tintblue:'#F1F6FE', tintgold:'#FBF4E7',
  },
  fontFamily:{ sans:['Inter','system-ui','sans-serif'], mono:['"JetBrains Mono"','monospace'] },
  borderRadius:{ DEFAULT:'16px', sm:'10px', lg:'20px' },
  boxShadow:{ soft:'0 1px 2px rgba(20,22,30,.04),0 12px 32px -20px rgba(20,22,30,.18)',
              lift:'0 2px 4px rgba(20,22,30,.05),0 24px 56px -24px rgba(20,22,30,.20)' },
  transitionTimingFunction:{ brand:'cubic-bezier(.22,.61,.36,1)' },
}}}
</script>
```
Provenance pill snippets:
```html
<!-- AI -->
<span class="font-mono text-[10px] uppercase tracking-wider px-2 py-0.5 rounded-full bg-tintblue text-ai-600 font-semibold">AI summary</span>
<!-- Human -->
<span class="font-mono text-[10px] uppercase tracking-wider px-2 py-0.5 rounded-full bg-tintgold text-human-600 font-semibold">Your call</span>
```

---

## 13. Mockup delivery checklist (gate)
- [ ] Tokens from §3 wired via the §12 config — no raw hex in markup.
- [ ] Blue/gold provenance applied correctly on every AI output and human decision (§2).
- [ ] Cockpit answers where am I / proving / weakest / next / avoid (when applicable).
- [ ] Stroked SVG icons only (Lucide/Heroicons); zero emoji.
- [ ] `cursor:pointer` + visible focus on all interactive elements; no scale-on-hover.
- [ ] AA contrast; color never the only signal; `<label for>` + `alt` + icon-button `aria-label`.
- [ ] Responsive verified at 1280 / 768 / 375; no horizontal scroll on mobile.
- [ ] `prefers-reduced-motion` respected; transitions 150–400ms.
- [ ] Reads calm and confident — no hype, no neon, no glow.

---

*Living document. When a shipped screen proves a new pattern, fold it back here. Page-specific
deviations live in `design/pages/<page>.md` and override this file for that page only.*
