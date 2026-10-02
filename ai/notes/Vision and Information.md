---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§11, §14), obsidian-vault/Ghost.md, obsidian-vault/Memory Fragments.md, Open Design Questions Q10b, Q14, Q17 (answered 2026-09-28)
status: derived
---

# Vision and Information

> [!success] Built — and enforced over the wire
> Online, the host **never sends** the body's client ghost positions, nor who is
> inside a haunted object; the body gets the anonymous "something is wrong with
> this" tell and the dust trail only. This is filtered when the packet is built,
> not when the frame is drawn, so there is nothing to datamine.
> **Not built**: ghosts do not see the body's fragment locations, and local
> shared-screen play has no asymmetry at all. See [[Implementation Status]].

The asymmetry that makes the game work. Ghosts know almost everything; the body
knows almost nothing and has to infer.

## Ghost vision

Ghosts can see:
- The body, anywhere on the map
- The body's [[Memory Fragment System|fragment locations]]
- Other ghosts

This is the key mechanic. Because ghosts see where the body *must go*, possession
stops being a random ambush and becomes **pre-positioning on a known route**. A good
ghost is already inside the right chair before the body enters the room.

Fragment placement is **randomized every match** (see
[[Memory Fragment System]]), so this knowledge cannot be banked between games — a
ghost's route-reading advantage is earned live, from the HUD, every match.

## Body vision

The body has limited vision and can see:
- The nearby environment
- Its own memory fragments
- Important objectives

The body cannot see:
- Ghosts
- Distant objects
- Hidden threats

## Reading the invisible

Since ghosts cannot be seen directly, the body plays off tells:

**Dust particles** — ghosts leave dust when they *run*, not when they walk. A moving
ghost that is in a hurry gives itself away; a patient one does not.

Dust does not let the body *do* anything to the ghost — it cannot be touched or
damaged. What dust buys is **avoidance**: it tells the body which way a threat went,
so it can route around the room that is about to be armed rather than walking into
it. It is a map-reading tell, not a targeting one.

That makes the run/walk choice a real decision for the ghost. Running gets you to
good furniture first — [[Object System|objects are first come, first served]] — but
it advertises the direction you are heading to the one player trying to guess exactly
that.

**[[Object System|Object states]]** — furniture escalates through three readable
stages:

| State | Signal |
| --- | --- |
| Normal | No indication |
| [[Haunted Objects\|Haunted]] | Small clues — slight movement, sounds, environmental effects |
| Attacking | Strong warning — shaking, audio cue, visual effects |

**Possessed mirrors** — a [[Object Catalog|Mirror]] with a ghost in it changes
appearance. Unlike dust, this tell is permanent while it lasts and tied to a fixed
location, so it reads as a *warning sign* rather than a trace: that shortcut is
compromised, decide whether you still want it.

> The stated goal is **prediction rather than unavoidable damage**. The body should
> lose Sanity to bad reads, not to ambushes it could never have seen.

The mirror tell is the clearest expression of that principle in the design — the
punishment is fully visible in advance, and taking it anyway is a choice.

## Role modifiers

Several roles exist specifically to bend this asymmetry:

- **Medium** — briefly sees all ghosts and haunted objects (see [[Body Role Catalog]])
- **Little Girl** — becomes invisible to distant ghosts, denying them the map-wide read
- **Shade** — immune to detection unless near the body and unpossessed

Related: [[Combat and Dodge]], [[Object System]]
