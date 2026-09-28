---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§6), obsidian-vault/Sanity.md, Open Design Questions Q1 + Q11 (answered 2026-09-28)
status: derived
---

# Sanity System

Sanity is the spine of the game. It is simultaneously the body's health bar, the
ghosts' spending currency, and the scoreboard that decides who gets the body next.

## One bar, both states

**Every player has a single Sanity value that follows them through every state.**
It is not two numbers — the bar you spend as a ghost is the bar you bring into the
body.

| | Value |
| --- | --- |
| Range | 0 – 100 |
| Starting value (all players, match start) | 100 |
| Cap | 100 |

## As the Body's health

While holding the body, Sanity only ever goes **down**. There is no regeneration in
[[Player States|Body State]].

It decreases from:
- **Passive drain** — always ticking down, even if untouched
- **Object attacks** — nearly every [[Object Catalog|object ability]] deals Sanity damage
- **Ghost abilities** — some [[Ghost Role Catalog|roles]] damage Sanity directly

At zero:
1. The current player is ejected from the body (see [[Body Ejection]])
2. **The ejected player's Sanity is reset to 100**
3. A new ghost takes control, bringing *their own current Sanity in with them* (see
   [[Body Possession System]])

The passive drain means there is no safe turtling. Standing still still kills you.

## As a Ghost's currency

Ghosts regenerate and spend.

**Income — 1 Sanity per second**, up to the cap of 100. This is the faucet; the body
has none.

**Spending** — in the [[Ghost Role Catalog|role designs]], every *Secondary* ability
costs Sanity: the Shade's Shadow Clone, the Poltergeist's mass-haunt, the Wraith's
Manifest. The Shade also *bleeds* Sanity passively for standing near the body while
unpossessed.

This is the game's central tension, and it survives intact:

> Do I spend Sanity now to steal control, or save it for when I become the body?

Because you carry your ghost Sanity into the body, a ghost who spent everything
winning the damage race takes the body on a short fuse. A patient ghost arrives at
100 but may never arrive at all.

Note the asymmetry the reset creates: **being ejected is not a punishment to the
pool.** You always come back to 100. What spending costs you is the length of your
*next turn*, not your long-term economy.

## Catch-up regeneration

The regen rate scales with how long you have gone without the body.

> **Rate = 1 + E Sanity per second**, where *E* is the number of body exchanges that
> have happened since you last held the body. *E* resets to 0 the moment you become
> the body.

So a player losing the damage race repeatedly gets richer, faster, every time the
body changes hands — and can eventually afford the expensive Secondary abilities that
win it back. The cap of 100 still applies, so this accelerates *how fast you refill*,
not how much you can hold.

This is the designed answer to lockout. See [[Balance Concerns]].

## As the scoreboard

Sanity damage dealt is tracked per ghost and determines succession. The standings are
shown on the [[Controls and HUD|HUD]]. See [[Body Possession System]].

Related: [[Core Gameplay Loop]], [[Combat and Dodge]], [[Lobby and Match Settings]]
