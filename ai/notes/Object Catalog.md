---
tags: [mayhem-manor, catalog, ai-generated]
source: obsidian-vault/Object.md, Open Design Questions Q13, Q17 (answered 2026-09-28)
status: derived
---

# Object Catalog

All 18 designed objects. Rules governing them live in [[Object System]].
Damage values are unspecified everywhere — every ability just says "Sanity Damage".

## Quick reference

| Object | Role | Primary CD | Consumable |
| --- | --- | --- | --- |
| Box | Lunge | 3s | — |
| Barrel | Lunge (rolls until impact) | 3s | — |
| Chair | Lunge | 3s | — |
| Bookshelf | Projectile + terrain | 1s | Secondary: 1 use |
| Dresser | Projectile + terrain | 1s | Secondary: 1 use |
| Silverware / Dishes | Projectile barrage | 2 uses | Yes — destroyed after 2 |
| Window | Cone projectile | 1 use | Yes |
| Candle | Mobile + flame cone | 1 use | Yes — melts either way |
| Doll | Mobile + melee | 5s / 2s | — |
| Door | Terrain | 0.5s / 1s | — |
| Painting | Mobile + portal + terrain | 3s / 10s | — |
| Mirror | Traversal scramble | — | — |
| Clock | Zone control (time slow) | 5s / 2s | — |
| Lamp | Zone control (vision) | 10s | — |
| Piano | Zone control (AOE shockwave) | 5s | — |
| Rug | Lunge (toggle) | 3s | — |

---

## Lunging furniture

### Box
- **Primary:** lunges toward the mouse cursor, dealing Sanity damage on impact — *3s*
- **Secondary:** none

### Chair
- **Primary:** lunges toward the mouse cursor, dealing Sanity damage on impact — *3s*
- **Secondary:** none

### Barrel
- **Primary:** rolls toward the cursor until it hits a wall or player, dealing Sanity
  damage on impact — *3s*
- **Secondary:** none

The barrel is the long-range member of this group — it travels until it connects,
so it threatens down a whole hallway rather than one tile.

### Rug
- **Primary:** roll or unroll, dealing Sanity damage on impact — *toggle, 3s*
- **Secondary:** none

---

## Projectile furniture

### Bookshelf
- **Primary:** throw a book from a **finite magazine** toward the cursor — *1s*
- **Secondary:** fall over, blocking the way and dealing Sanity damage on impact — *1 use*
- **Other:** the body can run into the fallen bookshelf repeatedly to break it and clear the path

### Dresser
- **Primary:** throw a shirt from a **finite magazine of clothes** toward the cursor — *1s*
- **Secondary:** fall over, blocking the way and dealing Sanity damage on impact — *1 use*
- **Other:** the body can run into the fallen dresser repeatedly to break it and clear the path

Mechanically identical to the Bookshelf — a reskin rather than a distinct design.

### Silverware / Dishes
- **Primary:** float for 2 seconds, then throw a barrage of plates and knives toward
  the cursor — *2 uses, then the object is destroyed*
- **Secondary:** none

The 2-second float is the longest telegraph in the catalog — high damage, fully readable.

### Window
- **Primary:** AOE cone of glass shards dealing Sanity damage — *1 use*
- **Secondary:** none

---

## Mobile furniture

### Doll
- **Primary:** move the doll with normal movement controls for 3 seconds — *5s*
- **Secondary:** slash a small knife dealing Sanity damage if close enough — *2s*

The only object that can chase. Movement plus a melee attack makes it a genuine
pursuer rather than a static threat.

### Candle
- **Primary:** animate the candle and move it with normal controls for 5 seconds.
  After 5 seconds the candle melts and is destroyed — *1 use*
- **Secondary:** while animated, send a cone of flame toward the cursor dealing
  Sanity damage. Melts and destroys the candle after use — *1 use*
- **Other:** destroyed either way — it is a one-shot commitment

---

## Terrain and traversal

### Door
- **Primary:** close or open the door — *0.5s*
- **Secondary:** lock a closed door for 2 seconds — *1s*
- **Other:** the body can run into a locked door repeatedly to break it. A closed but
  unlocked door simply opens when the body runs into it.

### Painting
- **Primary:** animate the painting and move it with normal controls for 3 seconds — *3s*
- **Secondary:** turn the painting into a portal for 3 seconds; if the body runs into
  it, they teleport to a **random other painting** on the map — *10s*
- **Other:** acts as a locked door blocking movement until broken. The body can run
  into it repeatedly to destroy it.

The most complex object in the catalog — it blocks, it walks, and it can fling the
body across the manor. See [[Balance Concerns]] on the random destination.

### Mirror
- **Effect while possessed:** *(passive — no activation, no cooldown)* the mirror
  still works, but it sends the body to a **random other mirror** on the map instead
  of its linked partner
- **Tell:** a possessed mirror **changes visually**. The body can see it is
  compromised before stepping through.
- **Primary / Secondary:** none — the ghost does nothing but occupy it
- **Other:** the body can walk into a mirror to teleport to its **colour-linked
  partner** elsewhere on the map

**The mirror network:**

- Links are **fixed** — the same pairs every match, not shuffled
- Pairs are **identified by colour**: the red mirror always goes to the other red
  mirror, and so on. The body can learn the network and route with it.
- A ghost holds **one object at a time**, so **nobody can possess both ends** of a
  pair

> [!note] Design change
> An earlier draft had the Primary simply *deny* the mirror for 2 seconds on a 1s
> cooldown. That was replaced: a possessed mirror is not switched off, it is
> **scrambled**. The shortcut still fires, it just dumps the body somewhere it did
> not choose.

This is a much better fit for the object. Denial would just make the body walk;
scrambling punishes the body for trusting a route, throws it off its fragment path,
and — because links are colour-coded and learnable — makes a corrupted mirror a
genuine betrayal of knowledge the player had earned.

**The tell changes what the object actually does.** Because a possessed mirror is
visibly compromised, an attentive body simply *will not use it* — so in practice the
Mirror is **deterrence**, not a trap. It springs only on players who are not looking,
or who take the gamble because the long way round costs them more.

That lands in a good place. The ghost re-acquires route denial, but the soft kind:
the body is not locked out, it is *discouraged*, and it always keeps the option to
accept a random exit. Meanwhile the ghost pays full price — pinned in an object,
unable to deal damage, while the body walks around it.

It is the only object in the catalog with **no ability at all**. Its entire function
is being occupied.

Mirrors are the body's fast-travel network and the only body mobility system that
appears nowhere else in the design documents.

---

## Zone control

### Clock
- **Primary:** create an aura of slowed time that slows **everything** inside it —
  players, objects, projectiles — for 5 seconds — *5s*
- **Secondary:** deal small Sanity damage to the body while it is in the time aura — *2s*

Note the aura slows *everything*, including other ghosts' attacks. It is not purely
an anti-body tool.

### Lamp
- **Primary:** reduce the nearby body's sight range for 3 seconds — *10s*
- **Secondary:** none

The only object that attacks [[Vision and Information|information]] rather than Sanity.

### Piano
- **Primary:** charge up an AOE attack that releases a shockwave in a radius, dealing
  Sanity damage on impact — *5s*
- **Secondary:** none

---

See also: [[Parked Ideas]] for the Bed, Table, Couch, ClockV2 and PianoV2 concepts
that are explicitly not to be built yet.
