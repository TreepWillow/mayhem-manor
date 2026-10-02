---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§8), obsidian-vault/Memory Fragments.md, Open Design Questions Q2, Q10, Q10b (answered 2026-09-28)
status: derived
---

# Memory Fragment System

> [!success] Built
> Implemented as the **Memory Fragments** game mode: own set per player, one per
> room, owner-only, collectable only in Body State, permanent across ejection, and
> the front door ends the match on touch.
> One rule is **not** built: ghosts watching the body do not see the body's
> fragments (see [[Vision and Information]]). See [[Implementation Status]].

The progress currency. Fragments are the reason to want the body at all.

## Rules

- **Each player has their own set of fragments.** Players never compete for the same
  pickup.
- Fragments are placed around the manor.
- A fragment is only visible to its owner — and to ghosts watching the current body
  (see [[Vision and Information]]).
- Collecting one removes it **for that player only**.
- Fragments can only be collected while in [[Player States|Body State]].
- **Collected fragments are permanent.** Once you have a fragment you keep it for the
  rest of the match. [[Body Ejection|Ejection]] takes nothing back.

## Persistence is what makes the match end

Because fragments never reset, every possession you win is banked progress and the
set can only ever get closer to complete. Match length is therefore bounded:

> *match length ≈ fragments needed ÷ how much body time anyone can accumulate*

A player who gets the body for ten seconds, grabs one fragment and is ejected has
made permanent progress. Over a contested match, everyone's set fills in — the
question is only who fills theirs first.

## How many, and where

**Fragments per player is a lobby setting**, configured under difficulty (see
[[Lobby and Match Settings]]). It is the primary dial on match length, with presets
provided.

**Placement is random, one fragment per room**, up to the configured count.

Three rules fall out of that:

- **No room ever holds two of your fragments.** Every fragment is a separate trip to
  a separate room — you can never clear two by walking into one place.
- **Randomized each match.** Ghosts cannot memorize ambush spots between games.
- **Fragment count is capped by room count.** You cannot ask for more fragments than
  the manor has rooms. See [[Lobby and Match Settings]] and [[Manor Design]].

## What one-per-room does to the match

It turns the body's objective into a **tour**. The route is a sequence of distinct
rooms in a random order, so the body is constantly crossing the manor rather than
working a corner, and it is exposed in transit between every pickup.

It also spreads the threat: at a high fragment count, most rooms in the manor hold a
fragment for *somebody*, so there is no quiet half of the map. Combined with
[[Vision and Information|ghosts seeing the current body's fragments]], every pickup is
a known destination with a known approach.

## Win condition

Collecting your full set does not win the match by itself. It **unlocks** the exit —
you must then reach the front door, which wins immediately (see [[Escape System]]).

## Classic Mode placement

- Placed around the manor
- Have visible map indicators
- Actively guide the player toward objectives

The indicators are deliberate: the body is *supposed* to be pulled toward known
locations, because that is what makes ambush prediction possible for ghosts.

## Designed variants

Listed as future possibilities:

- Hidden fragments revealed only when nearby
- Pure random exploration
- Limited-information modes
- "Longest time with body" as an alternative to fragments entirely

## The design consequence

Because fragments only tick up while you hold the body, **body time is the real
scoring resource**. Every other system in the game is a fight over body time.

Related: [[Body Possession System]], [[Escape System]], [[Lobby and Match Settings]]
