---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§9), obsidian-vault/Object.md, Open Design Questions Q10, Q10b, Q13, Q17 (answered 2026-09-28)
status: derived
---

# Manor Design

> [!success] A floor plan exists
> Ten areas — Library, Dining Room, Study, Conservatory, the Gallery, Kitchen,
> Scullery, Entrance Hall, Drawing Room, Billiard Room — built to the rule that a
> trap only threatens the body if the body must walk past it. Walls, doors and
> destructible blocking all work; **mirrors and painting portals do not exist**.
> See [[Implementation Status]].

## Structure

The manor is **one connected floor** (one map, the Great House, has four: see
[[Implementation Status]]) containing:

- Rooms
- Hallways
- [[Object Catalog|Objects]]
- Obstacles
- [[Memory Fragment System|Memory fragment]] locations

## Traversal layers

The map is not just walls and doors — several systems move players around:

| Layer | Who uses it |
| --- | --- |
| Walls | Block the body; ghosts pass through freely |
| Doors | Openable, closable, lockable, breakable |
| Mirrors | **Fast travel** between fixed, colour-paired mirrors, for the body and, since 2026-12-31, for ghosts too |
| Painting portals | Teleport the body to a *random* other painting |

Mirror linking means level layout has a second topology laid over the physical one.
It is **fixed and colour-coded** — the red mirror always leads to the other red
mirror — so it is *learnable*, and a returning player routes with it deliberately.

That topology cannot be shut down, but it can be **corrupted**: a ghost possessing a
[[Object Catalog|Mirror]] makes it dump the body at a random mirror instead of its
partner. A possessed mirror is **visibly changed**, so the body can see the shortcut
has stopped being trustworthy and route around it.

Two things follow for layout:

- A scrambled exit must be a meaningful setback, not a coin flip that sometimes helps
  the body — so mirrors should not cluster near each other or near the front door
- Because the corruption is visible, **the walking route between two mirrors matters
  as much as the mirrors do**. A possessed mirror only costs the body something if
  going the long way is genuinely worse.

## Destructible blocking

Ghosts can obstruct routes with fallen Bookshelves, fallen Dressers, locked Doors,
and Paintings. All of them are breakable by the body running into them repeatedly.

> Nothing can permanently seal a route — blocking buys time, it never wins.

## Level design implications

- Fragment placement defines the body's route, and ghosts can see that route
  (see [[Vision and Information]]) — so **room layout is effectively ambush layout**
- **Room count is the hard ceiling on match length.** Fragments are placed one per
  room, so a manor with 8 rooms cannot support a 10-fragment match at all. Room count
  is a *balance* number, not just a scale number — see [[Lobby and Match Settings]]
- Placement is **random per match**, so there are no designed-in good and bad fragment
  spots. **Every room must be worth visiting and worth ambushing**, because every room
  will eventually be both. A dull room is not a dull corner of the map — it is a dull
  objective that some player will be sent to
- Because no room holds two fragments, the body is always **in transit**. Hallways and
  connections carry as much of the game as the rooms do
- Rooms need enough furniture to be threatening but enough space to
  [[Combat and Dodge|dodge]] in
- Since only one ghost can occupy an object, and objects are claimed **first come,
  first served** with no way to displace the holder, room object-density is a hard cap
  on how many ghosts can meaningfully contest a space — a sparse room is won by
  whoever ran there first
- The front door is the fixed climax location — see [[Escape System]]

## Future expansion

- Teleporting hallways
- ~~Additional floors~~ built, as the Great House

Related: [[Object System]], [[Development Roadmap]]
