---
tags: [mayhem-manor, catalog, ai-generated]
source: obsidian-vault/Game Modes.md, README.md (§15), obsidian-vault/Daylight Timer.md, Open Design Questions Q5, Q10, Q12 (answered 2026-09-28)
status: derived
---

# Game Mode Catalog

> [!success] Two modes built
> **Classic** (as "Memory Fragments") and a body-time scoring mode shipped in the
> lobby as "King of the Hill".
> ⚠️ That second one is this catalog's **Timed** scoring, not its King Of The Hill —
> the *without being hit* rule and the damaging trail are not built. See
> [[Implementation Status]].

Six modes appear across the documents. They vary the *win condition*, not the core
[[Core Gameplay Loop|loop]] — except Ghost Hunt, which changes the game entirely.

Mode is chosen in the lobby alongside the difficulty settings that tune it — fragment
count, player-count scaling, and the presets that bundle them. See
[[Lobby and Match Settings]].

---

## Classic

The default. First player to collect all their
[[Memory Fragment System|memory fragments]] **and reach the front door** wins.

Collecting the set unlocks the exit; touching the door ends the match immediately.
There is no escape channel — see [[Escape System]]. Fragments collected are permanent
across possessions, so progress only accumulates.

Fragment count per player is a difficulty setting, which makes Classic's length
directly tunable in the lobby.

## Manor Mayhem

Multiple players can escape. The match continues after the first escape — so
finishing is about placement, not a single winner.

## Timed

The match ends when the [[Escape System|Daylight Timer]] runs out. The winner is
decided by **most memory fragments and/or most time possessed**.

Notable as the only mode that scores *body time directly* rather than through
fragments — which is what body time actually represents everywhere else.

## King Of The Hill

A player wins by surviving as the body for a set length of time **without being hit**.

Twist: the body leaves behind a temporary [[Sanity System|Sanity]]-damaging trail
that fades over time, so the body cannot hold a safe corner and must keep circulating
through the manor.

This is the only mode that solves camping with a mechanic rather than a timer.

## Hide and Seek

One player starts as the body and hunts the other ghosts. When a ghost is found they
either **swap roles or become infected**.

> [!bug] Undecided
> "Swap or infect" is written as an unresolved either/or, and *infection* is a
> mechanic that exists nowhere else in the design. See [[Open Design Questions]].

## Ghost Hunt

Fully asymmetric — **one Ghost versus many Bodies**.

- The single Ghost is a "super Ghost" with elevated abilities
- Multiple bodies hunt it and try to capture it without dying
- **Ghost wins** when all Bodies are dead
- **Bodies win** when the Ghost is captured

This inverts every core assumption: many bodies instead of one, a visible hunt
target, capture instead of Sanity, and no body rotation at all. It needs its own
balance pass and its own set of verbs — *capture* is undefined.

---

## Listed as future possibilities

- Time limit variants
- Hidden fragment modes
- Team modes
- "Longest time with body" scoring

Related: [[Memory Fragment System]], [[Escape System]]
