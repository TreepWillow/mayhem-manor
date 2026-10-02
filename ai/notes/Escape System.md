---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§15), obsidian-vault/Memory Fragments.md, obsidian-vault/Daylight Timer.md, Open Design Questions Q5 (answered 2026-09-28)
status: derived
---

# Escape System

> [!success] Front door built; Daylight Timer not
> In Memory Fragments mode, collecting your set unlocks the front door in the
> Entrance Hall and touching it ends the match immediately — no escape channel,
> as written. The **Daylight Timer is not implemented**, so no mode ends on time.
> See [[Implementation Status]].

How a match is actually won.

## Front door escape

The body cannot leave until **all personal [[Memory Fragment System|memory fragments]]
are collected**.

Once they are:

1. Reach the front door
2. **You win.**

That is the whole system. There is **no escape channel** — no cast time, no
stationary window, no "survive N seconds at the door". Touching the door with a full
set is the win.

> [!note] Design change
> An earlier draft of the GDD (§15) specified a channel the body had to survive.
> It was cut deliberately: it existed for drama rather than for play. Reaching the
> door *is* the climax, because the last fragment already tells every ghost exactly
> where you are going.

The tension the channel was meant to create is still there, it just lives earlier in
the run: once you pick up your final fragment, ghosts know your destination is fixed
and the route to it is the ambush zone. The door is not a fight, it is a finish line.

This also removes the door-camping problem outright. There is no window during which
seven ghosts can park in the furniture around the exit and burn you down — if you
touch the door, the match is over.

## Daylight Timer

An alternate ending condition used by some [[Game Mode Catalog|game modes]].

The Daylight Timer counts down to dawn. When it expires, **all ghosts are forced out
of the body**, and the body walks free of possession — ending the match.

This is a match-length guarantee: it caps how long a contested match can run.

> [!note] Interaction
> The [[Object Catalog|ClockV2]] concept in [[Parked Ideas]] lets a ghost trade
> their own next starting Sanity to *speed up* the Daylight Timer — a way to force
> the match to end early. That is currently the only designed lever on this timer.

Related: [[Game Mode Catalog]], [[Manor Design]], [[Memory Fragment System]]
