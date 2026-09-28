---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§2), obsidian-vault/Body.md, obsidian-vault/Ghost.md, Open Design Questions Q1, Q2, Q5 (answered 2026-09-28)
status: derived
---

# Core Gameplay Loop

The match has no rounds and no downtime. Every player is always doing one of two
jobs, and they swap jobs constantly.

## The loop as written

1. Ghosts explore the manor
2. Ghosts possess [[Object Catalog|objects]]
3. Ghosts wait and prepare attacks
4. Ghosts trigger object abilities
5. Body loses [[Sanity System|Sanity]]
6. The ghost with the highest Sanity damage becomes the next body
7. The new body collects [[Memory Fragment System|memory fragments]]
8. Ghosts track and sabotage the body
9. Body reaches the front door with a full set
10. Body wins — reaching the door **is** the escape, there is no channel
    (see [[Escape System]])

## The loop as two simultaneous jobs

The list above is really one loop seen from two seats. Both run at the same time:

**As the Body** — a race under pressure.
Move, collect your fragments, dodge, and survive long enough to reach the door.
You are alone, half-blind, and permanently bleeding Sanity.

**As a Ghost** — a hunt and a contest.
You know where the body is and where it is going. Travel to a useful object, commit
to it, and time an attack. But you are not just trying to stop the body — you are
trying to land **more damage than the other ghosts**, because that is what wins you
the seat, and the [[Controls and HUD|HUD shows you the standings]] while you do it.
You are also refilling Sanity at 1/sec the whole time, so patience is literally
income. See [[Body Possession System]].

## Why the swap matters

Losing the body is not elimination and not a spectate screen. It moves you to the
other half of the game, which is equally active. This is the structural idea the
rest of the design should protect.

## Pacing

A match is a sequence of possessions. Progress ([[Memory Fragment System|fragments]])
accrues only while you hold the body, so total match length is roughly
*fragments needed ÷ how long anyone can survive a turn*.

Both halves of that are now tunable: fragments per player is a
[[Lobby and Match Settings|lobby setting]], and how long a turn lasts is governed by
the [[Sanity System|Sanity]] the incoming body brings in with them.

Because fragments are **permanent**, the match is monotonic — every possession
anyone wins moves somebody closer to the door, and no one is ever sent backwards.

Related: [[Player States]], [[Escape System]]
