---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§4), obsidian-vault/Body.md, obsidian-vault/Ghost.md, obsidian-vault/Possessing Object.md, Open Design Questions Q4, Q7 (answered 2026-09-28)
status: derived
---

# Player States

Every player is always in exactly one of three states. Players start a match as
ghosts.

```
        [ Ghost ] ──possess object──> [ Possessing Object ]
            ▲   ▲                              │
            │   └──────release object──────────┘
            │
   ejected  │  wins the damage race
   (Sanity  │  ([[Body Possession System]])
    hits 0) │
            ▼
        [  Body  ]
```

---

## Body State

Controls the human body. Exactly one player at a time.

**Can:**
- Move around the manor
- Collect [[Memory Fragment System|memory fragments]]
- Use a [[Body Role Catalog|Body Role]] ability
- [[Combat and Dodge|Dodge]] object attacks
- Break environmental obstacles (fallen furniture, locked doors, paintings)

**Cannot:**
- See ghosts
- Leave before collecting all personal fragments
- See far — vision is limited
- Stop losing [[Sanity System|Sanity]]; it drains passively at all times and does
  **not** regenerate in this state

**Sanity on entry:** the incoming player brings their current ghost Sanity with them —
they do not start at full. See [[Body Possession System]].

---

## Ghost State

The default state. Everyone not holding the body.

**Can:**
- Move through walls
- See the body anywhere on the map
- See other ghosts
- See the body's fragment locations
- Possess objects
- Use a [[Ghost Role Catalog|Ghost Role]] ability

**Cannot:**
- Collide with the body
- Damage other ghosts
- Possess at range — must physically travel to the object first
- Possess more than one object at a time
- Take an object off another ghost — possession is first come, first served

**Sanity:** regenerates at 1/sec (faster the longer you go without the body), capped
at 100, and is reset to 100 on [[Body Ejection|ejection]]. See [[Sanity System]].

**Visibility:** invisible to the body, but *running* leaves dust particles. Walking
does not. This is the body's only passive read on ghost positions.

---

## Possessing Object State

A ghost inhabiting a piece of furniture. See [[Object System]].

**Entering:** move into **contact range** — touching or immediately beside the
object — and activate Possess. The object must be unoccupied.

**While possessing:**
- Cannot move around the map — you are anchored to the object
- Can trigger that object's Primary and Secondary abilities
- Can stay indefinitely
- Can leave voluntarily

**Leaving:** activate Possess again.
*Exception:* cannot leave during an active attack.

The immobility is the cost. Possessing is a commitment to a position, and picking
the wrong piece of furniture means watching the body walk past out of range.

Related: [[Vision and Information]], [[Core Gameplay Loop]]
