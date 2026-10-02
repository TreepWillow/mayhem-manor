---
tags: [mayhem-manor, catalog, ai-generated]
source: obsidian-vault/Ghost Roles.md, README.md (§13), Open Design Questions Q1, Q3 (answered 2026-09-28)
status: derived
---

# Ghost Role Catalog

> [!success] Selectable, as balance knobs
> All four are pickable in the lobby and locked for the match, applied as numeric
> modifiers (speed, regen, possession range, damage, dust) because this catalog
> gives no numbers. The abilities described below are **not** implemented. The
> Banshee is flagged `(!)` in the lobby as the placeholder it is.
> See [[Implementation Status]].

Ghost Roles give each player a distinct playstyle while hunting the body. Every role
follows the same shape: a **Primary** ability on a plain cooldown, a **Secondary**
that costs [[Sanity System|Sanity]] *and* a cooldown, and a set of passives.

> The Sanity cost on every Secondary is the recurring pattern — the strong option
> always mortgages your next turn as the body.

**Selection:** picked in the lobby, locked for the match, and reused every time you
are ejected back into ghost form. Duplicates between players are allowed. See
[[Lobby and Match Settings]].

---

## Shade — the assassin

Fragile, mobile, punished for loitering.

- **Primary — Teleport:** teleport to the mouse cursor's location (not out of
  bounds) — *3s*
- **Secondary — Shadow Clone:** spawn a clone that wanders and can attack the body
  **once**, then dies. Invisible, but leaves dust particles when running like any
  ghost — *costs Sanity + 5s*
- **Passives:**
  - Slow walking speed
  - Immune to detection unless near the body **and** not possessing an object
  - Being near the body while unpossessed **drains the Shade's Sanity**

The Shade trades ground movement for teleport mobility and pays rent for standing
near its target. The clone is notable as the only ghost-side unit that acts on its
own besides [[Haunted Objects|haunted objects]].

With ghost regen defined at 1 Sanity/sec, the proximity drain now has a clear
benchmark: **it only means anything if it outpaces 1/sec**, and it is the one drain
in the game that competes directly against the faucet. See [[Balance Concerns]].

---

## Poltergeist — the trapper

Plays the map rather than the moment. See [[Haunted Objects]].

- **Primary — Haunt Object:** spend 1 charge to haunt the nearest object for 30
  seconds — *regains 1 charge every 10s, max 3*
- **Secondary — Mass Haunt:** haunt all nearby objects for 5 seconds — *costs Sanity + 10s*
- **Passive:** haunted objects **do not tick down** their haunted timer while near a
  Poltergeist

The charge system makes this the only role with burst-then-recharge resourcing. The
passive turns a Poltergeist standing in a room into a permanent minefield.

---

## Wraith — the brawler

Commits to direct confrontation.

- **Primary — Chase:** gain a temporary speed boost — *cooldown unspecified*
- **Secondary — Manifest:** become visible on the map, slower, and unable to possess
  objects for a duration; when the duration ends, release an AOE explosion —
  *costs Sanity + 15s*
- **Passive:** after being affected by a Body ability, deals **bonus Sanity damage**
  on the next successful hit

Manifest is the only ability that voluntarily surrenders ghost invisibility — a
telegraphed, committed threat the body can see coming and must physically flee.
The passive rewards the Wraith for eating the body's counterplay.

---

## Banshee — *placeholder*

> [!bug] Incomplete
> Defined by name only. No effects and no cooldowns are written.

- **Primary — Shriek:** *(no effect defined)* — *no cooldown*
- **Secondary — Lullaby:** *(no effect defined)* — *no cooldown*
- **Passives:** none

The names suggest a sound/area-denial or a debuff role, but nothing is specified.
See [[Open Design Questions]].

---

## Unfilled slot

The source file ends with a blank `Name` template row, indicating at least one more
role was planned.

---

See [[Parked Ideas]] for the **Phantom**, a fifth role that was designed and then
explicitly marked "do not use".

Related: [[Body Role Catalog]], [[Balance Concerns]]
