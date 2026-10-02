---
tags: [mayhem-manor, catalog, ai-generated]
source: obsidian-vault/Body Roles.md, README.md (§13), Open Design Questions Q3, Q5 (answered 2026-09-28)
status: derived
---

# Body Role Catalog

> [!success] Selectable, as balance knobs
> All five are pickable in the lobby and locked for the match, applied as numeric
> modifiers (speed, drain, dodge cooldown, i-frames) because this catalog gives no
> numbers. The abilities described below are **not** implemented. The Paranormal
> Investigator is flagged `(!)` in the lobby for its undefined miss penalty.
> See [[Implementation Status]].

Body Roles are the kit the player gets while holding the body. Each one is a single
activated ability layered on top of the universal [[Combat and Dodge|Dodge]].

**Selection:** picked in the lobby alongside a [[Ghost Role Catalog|Ghost Role]],
locked for the match, and reused on every possession — your first turn as the body
and your fifth use the same role. Duplicates between players are allowed. See
[[Lobby and Match Settings]].

| Role | Ability | Cooldown | Answers |
| --- | --- | --- | --- |
| Cleric | Crucifix | 25s | Burst damage |
| Paranormal Investigator | Exorcise | 10s | Possessed objects |
| Little Girl | Sneak | 15s | Ghost map vision |
| Medium | Sense | 10s | Not knowing where threats are |
| Athlete | Dash | 5s | Positioning |

---

## Cleric
**Crucifix** — *25s cooldown*
Gain immunity for 5 seconds.

The longest cooldown and the bluntest effect: a panic button for walking through a
known-dangerous room, or for forcing the last stretch of the run to the
[[Escape System|front door]] once your final fragment has told every ghost where you
are headed.

## Paranormal Investigator
**Exorcise** — *10s cooldown*
Click on an object. If it is a Ghost Possessed Object, cast the ghost out and **stun
them for 3 seconds**.

The only ability in the game that directly punishes a ghost. It converts a correct
read into tempo — an exorcised ghost loses their object *and* three seconds of travel
time.

> [!warning] No miss penalty is defined. See [[Balance Concerns]].

## Little Girl
**Sneak** — *15s cooldown*
Become invisible to distant ghosts for 10 seconds.

Directly attacks the ghosts' core advantage — seeing the body anywhere on the map
(see [[Vision and Information]]). Nearby ghosts still track you, so it is an
escape/reposition tool rather than full stealth.

## Medium
**Sense** — *10s cooldown*
See all ghosts and [[Haunted Objects|haunted objects]] on the map for 3 seconds.

The information role. Turns the body's blindness into a brief, periodic map read —
a snapshot to plan a route around, rather than continuous vision.

## Athlete
**Dash** — *5s cooldown*
Dash in a direction.

The shortest cooldown and the simplest effect.

---

> [!note] Structural gap
> The GDD (§13) states Body Roles provide "passive bonuses **and** active abilities",
> but no Body Role has a passive defined — unlike every
> [[Ghost Role Catalog|Ghost Role]], which has both. See [[Open Design Questions]].

Related: [[Combat and Dodge]], [[Player States]]
