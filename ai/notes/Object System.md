---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§10, §11), obsidian-vault/Possessing Object.md, obsidian-vault/Object.md, Open Design Questions Q4, Q7, Q13 (answered 2026-09-28)
status: derived
---

# Object System

Objects are the ghosts' entire arsenal. A ghost with no furniture nearby is harmless.

## Rules

- Only ghosts can possess objects
- **Only one ghost per object at a time** — furniture is a contested resource
- **Only one object per ghost at a time** — you cannot hold two pieces of furniture
- Objects only damage the body, never other ghosts
- Each object has unique abilities
- A ghost must physically travel to an object to possess it — no ranged possession
- While possessing, the ghost **cannot move around the map**

## Possess range

**Contact range.** The ghost must be touching the object or immediately beside it.
There is no reach on this ability — closing the last bit of distance is part of the
cost of committing to a piece of furniture.

This is the number that sets the pace of ghost repositioning: at contact range,
choosing the wrong object is a full walk away from fixing it.

## Contention

**First come, first served.** The first ghost to possess an object owns it until they
leave voluntarily.

- A ghost **cannot** be pushed, displaced or contested out of an object by another ghost
- The only forced removal in the game is the Paranormal Investigator's **Exorcise**
  (see [[Body Role Catalog]]) — a *body* ability, not a ghost one

So furniture is claimed by arriving first, and in a crowded room the good objects go
early. Combined with the one-object-per-ghost rule, room object-density is a hard cap
on how many ghosts can meaningfully threaten a space — see [[Manor Design]].

## Properties

Every object defines:

- A unique attack
- A unique [[Sanity System|Sanity]] damage value
- A unique cooldown
- A unique warning effect

Most have a **Primary** ability and some have a **Secondary**. See [[Object Catalog]].

## Design vocabulary

The catalog clusters into a few recurring verbs:

| Verb | Examples |
| --- | --- |
| **Lunge** — melee burst toward the cursor | Box, Chair, Barrel |
| **Projectile** — ranged chip damage from a magazine | Bookshelf, Dresser, Silverware, Window |
| **Terrain** — block or reshape the route | Door, Bookshelf (fall), Dresser (fall), Painting |
| **Zone control** — area effect over time | Clock, Piano, Lamp |
| **Mobile** — the object gets to walk around | Doll, Candle, Painting |
| **Traversal scramble** — corrupt the body's shortcuts, passively | Mirror |

## Consumable objects

Several objects are destroyed after use — Candle, Window, Silverware (2 uses),
and the one-shot "fall over" abilities on Bookshelf and Dresser.

This means **the manor disarms itself over a long match**. Late game structurally
favours the body, which acts as a soft pacing mechanism on match length.

**Changed by the designer, 2026-12-31:** used-up things come back. In the prototype that is
30 seconds later (a GUESS, in Settings; 0 brings back the rule above).

## Object warning states

See [[Vision and Information]] for the Normal → Haunted → Attacking escalation, and
[[Haunted Objects]] for the autonomous-trap variant.

Related: [[Object Catalog]], [[Ghost Role Catalog]]
