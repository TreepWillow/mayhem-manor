---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§7), Open Design Questions Q1 + Q2 (answered 2026-09-28)
status: derived
---

# Body Ejection

The moment a player loses the body.

**Trigger:** the body's [[Sanity System|Sanity]] reaches zero.

**Effects on the ejected player:**
- Returns to [[Player States|Ghost State]]
- **Sanity is reset to 100** — the full pool, immediately
- Launched a short distance from the body
- Direction is away from the body
- Briefly loses positioning advantage
- **Keeps every [[Memory Fragment System|memory fragment]] collected.** Fragments are
  permanent for the rest of the match; nothing is lost on ejection
- Catch-up regen begins accumulating again (see [[Sanity System]])

**Effects on the world:**
- A new ghost takes control per [[Body Possession System]]
- The body itself persists — it is the same body, with a new mind in it

## What ejection actually costs

Not resources. You leave with a full Sanity bar and all your progress banked.

What you lose is **tempo**: the launch drops you in open space, unpossessed, while
your rivals are already anchored inside good furniture, and every second you are not
the body is a second you are not collecting fragments.

That framing matters for how the game feels — losing the body is a setback in the
race, never a wipe of what you earned.

Related: [[Body Possession System]], [[Sanity System]], [[Memory Fragment System]]
