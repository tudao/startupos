# AI Startup OS — Design System (Direction Selection)

> ## ✅ DECISION (2026-06-18): **Direction #2 — "Evidence Engine"** is locked.
> The build-ready system now lives in **[`MASTER.md`](./MASTER.md)** — use that to mock up
> any screen. Reference build: [`prototype-2-evidence.html`](./prototype-2-evidence.html)
> (Codex-reviewed; "AI startup COO" overclaim and scope-creep trimmed).
> This file is kept as the **decision record** for why #2 was chosen over #1 and #3.

---

## (Original proposal — three directions)


> **Product:** AI Startup OS — a stage-based AI operating system that helps founders
> diagnose where their startup is, see what evidence is missing, and decide what to do
> next. The launch wedge is the **SaaS Founder Plugin**.
>
> **Parent brand:** [AISHI Lab](../../aishilab/DESIGN_SYSTEM.md) —
> *AI for scale and pattern, the specialist for judgment and accountability. Empower, not replace.*

This product **inherits the AISHI Lab design system** rather than inventing a new one.
The brand thesis maps onto the product almost perfectly: the AI does the heavy lifting
(diagnose, gather, draft, score), and a named human — the founder — owns every call. The
core visual signal of the brand is therefore the core signal of the product:

> **Blue = the machine. Gold = the human.**
> AI-generated content carries a **blue** accent; what the founder authors, approves, or
> decides carries **gold**. In this product that becomes a literal feature: AI-scored
> evidence vs. *your call*.

---

## 1. Why these three directions

All three prototypes share the same DNA (light canvas, one blue accent, gold human-signal,
restraint over flash, no hype). They differ in **personality and what the landing page
leads with** — pick the one that matches how you want founders to feel in the first 5 seconds.

| # | Direction | Leads with | Type system | Personality | Best if… |
|---|-----------|-----------|-------------|-------------|----------|
| **1** | **Cockpit Clarity** | A calm product peek + crisp copy | System font (SF/Inter), mono kickers | Apple-clean, precise, premium | You want the purest AISHI brand expression — confident and uncluttered |
| **2** | **Evidence Engine** | A live **bento dashboard** | Inter + JetBrains Mono | Product-forward, data-confident, "platform" | You want founders to *see* the cockpit and feel it's a serious operating tool |
| **3** | **Mentor Warmth** | A hand-written-style mentor note | Fraunces (serif) + Inter | Editorial, human, encouraging | You want to win on the emotional layer — *less alone, more focused, honest* |

**My recommendation:** **Direction 1 (Cockpit Clarity)** as the default — it's the
truest read of the AISHI brand and the cleanest base to scale into the actual product UI.
Borrow the **bento hero from #2** for a future "Product" page, and the **warm voice from
#3** for onboarding, daily greetings, and weekly recaps (the emotional layer the blueprint
calls for). You don't have to choose only one personality forever — choose the **landing
lead**, and we fold the best of the others into the right surfaces.

---

## 2. Shared tokens (all three inherit these)

```css
:root{
  /* Accent — AI blue (the machine) */
  --ai-400:#3B8CFF; --ai-500:#0071E3; --ai-600:#0058B8;
  --bridge-500:#6B6BFF;                /* indigo — logo + scroll bar only */
  /* Secondary signal — Human gold (the founder's call) */
  --human-400:#C8923A; --human-500:#B97E22; --human-600:#9C6914;
  /* Canvas + lines (light-first) */
  --bg:#FFFFFF; --bg-2:#FAFAFC; --bg-3:#F5F5F7;
  --surface:#FFFFFF; --hairline:#D2D2D7; --hairline-soft:#E8E8ED;
  /* Text */
  --text:#1D1D1F; --text-muted:#6E6E73; --text-faint:#86868B;
  /* Functional */
  --success:#1A9E5E; --warning:#B97E22; --danger:#D7263D; --info:#0071E3;
  /* Signature gradient — logo + scroll bar only, never flooded */
  --grad:linear-gradient(120deg,#0071E3 0%,#6B6BFF 100%);
  /* Space / radius / motion */
  --radius:18px; --radius-sm:12px;
  --ease:cubic-bezier(.22,.61,.36,1);
}
```

- **Spacing scale:** `8 · 16 · 24 · 40 · 64 · 104` px
- **Radius:** cards `18px`, controls `12px`, pills/buttons `999px`
- **Elevation:** soft neutral shadows, never colored glows
  `0 1px 2px rgba(0,0,0,.04), 0 8px 24px -16px rgba(0,0,0,.12)`
- **Motion:** micro-interactions 150–250ms; scroll reveals 600–800ms; honor
  `prefers-reduced-motion`. Motion confirms, it never performs.

### Where the directions diverge (the only deltas)

| Token | #1 Cockpit | #2 Evidence | #3 Mentor |
|-------|-----------|-------------|-----------|
| Display font | System (SF Pro / Inter) | Inter 800 | **Fraunces** (serif) |
| Mono voice | SF Mono | JetBrains Mono | — (warm, less technical) |
| Canvas | Pure white `#FFFFFF` | White + cool grey bento `#F4F5F8` | Warm paper `#FFFDFB / #FBF7F1` |
| Primary button | Blue fill | Blue fill | Ink fill (gold reserved as warmth) |
| Gold usage | Signal only | Signal only | Signal **+ warmth** (tints, accents) |
| Corner radius | 18px | 16px | 20px |

---

## 3. Product UX principles (carry into the app, not just the landing)

These come straight from the product blueprint and should govern every screen:

1. **The cockpit, never an empty chat box.** The first thing a founder sees is *where am I,
   what am I proving, what's weakest, what's next, what to avoid* — answered.
2. **Score from evidence, not enthusiasm.** Confidence meters and stage badges are driven by
   evidence strength (opinion → interview pattern → behavioral signal → payment → retention).
3. **Make the blue/gold provenance visible.** Tag AI summaries/signals blue; tag founder
   decisions and "verify" actions gold. This is brand equity *and* a trust feature.
4. **One focus, with a guardrail.** Surface a single riskiest assumption and an explicit
   "don't do this yet" — never a 40-item dump.
5. **The emotional layer is a feature.** Daily greeting, today's focus, weekly "what you
   learned" recap, small-wins log. Honest but encouraging — never punishing, never hype.
6. **Voice:** confident, plain, warm. Say *empower / sharpen / augment*. Avoid
   *replace / automate-away / autonomous* when describing what we do to the founder's work.

---

## 4. Accessibility & quality bar (non-negotiable)

- WCAG **AA** minimum: 4.5:1 body text, 3:1 large text/UI. `--text-faint` is decoration only.
- Visible keyboard focus rings (2px AI-blue, no glow).
- Icons are **stroked SVG** (Lucide / Heroicons), never emoji or Unicode glyphs.
- `cursor:pointer` on every clickable element; hover gives color/shadow feedback, never layout shift.
- Responsive verified at 375 / 768 / 1024 / 1440; no horizontal scroll on mobile.
- `prefers-reduced-motion: reduce` shows final states with no transition.

---

## 5. How to review & decide

1. Open all three in a browser:
   - `design/prototype-1-cockpit.html`
   - `design/prototype-2-evidence.html`
   - `design/prototype-3-mentor.html`
2. Judge the **first 5 seconds** of each: which personality is the founder you want to attract?
3. Tell me your pick (or a mix, e.g. "**#1 base, #3 voice**"). I'll then:
   - Lock the chosen direction into this file as the single source of truth,
   - Persist it to a `MASTER.md` + page-overrides structure, and
   - Build out the real product surfaces (onboarding diagnosis, the cockpit, weekly review)
     on the locked system.

*Living document — once a direction is chosen, this becomes the product's source of truth and
folds proven patterns back in as we ship.*
