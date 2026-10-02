---
tags: [mayhem-manor, system, ai-generated]
source: Open Design Questions Q3, Q10, Q10b, Q12 (answered 2026-09-28)
status: derived
---

# Lobby and Match Settings

> [!success] Built
> Role selection, who starts with the body, game mode and the fragment count are
> all live in the online lobby, replicated to every peer. The fragment slider stops
> at the manor's room count and **says so in words**, as this note asks.
> Difficulty **presets** and player-count scaling are not built. See
> [[Implementation Status]].

Everything configured before the match starts. The lobby is where roles are locked
and where the game's difficulty is tuned by the players themselves.

## Role selection

Each player picks **both** of their roles in the lobby:

- A [[Body Role Catalog|Body Role]] — used every time they hold the body
- A [[Ghost Role Catalog|Ghost Role]] — used every time they are a ghost

Rules:

- **Locked for the match.** Roles are not re-chosen on possession changes.
- **Persistent.** You get the same Body Role on your first possession and your
  fifth; the same Ghost Role every time you are ejected back out.
- **Duplicates allowed.** Multiple players may pick the same role. No mirror-match
  restriction.

Because a player's pair is fixed for the whole match, the Body Role and Ghost Role
choices interact: a player is committing to one hunting style *and* one survival
style at the same time, and everyone else can see and plan against both.

## Difficulty settings

Match parameters are exposed as lobby settings rather than hard-coded, so a group can
tune the game to its own player count and skill level. **Presets** are provided for
convenience.

Confirmed as settings:

| Setting | Why it varies |
| --- | --- |
| **[[Memory Fragment System\|Memory fragments]] per player** | Sets match length directly |
| **Scaling for player count (2–8)** | At 8 players the body faces 7 armed ghosts; at 2 it faces 1 |

> [!warning] Hard constraint on the fragment slider
> Fragments are placed **one per room**, so **fragments per player cannot exceed the
> number of rooms in the manor**. The slider's maximum is a property of the loaded
> map, not a fixed number — and a small map silently caps how long a match can be
> made. Worth surfacing in the lobby UI rather than just clamping.

The player-count problem is real — [[Sanity System|Sanity]] totals, drain rate and
fragment counts all mean something different at 2 players than at 8 — and the design
answers it by **handing the dials to the players** rather than by auto-scaling.

> [!note] Implication for tuning
> Because these are player-facing settings, the presets *are* the balance pass that
> most groups will ever see. The default preset matters far more than the range of
> the sliders.

Related: [[Game Mode Catalog]], [[Technical Design]], [[Balance Concerns]]
