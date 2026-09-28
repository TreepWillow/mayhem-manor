---
tags: [mayhem-manor, system, ai-generated]
source: obsidian-vault/Haunted.md, obsidian-vault/Ghost Roles.md
status: derived
---

# Haunted Objects

A *haunted* object is an autonomous trap — furniture left armed by a ghost who is
no longer inside it.

## Behaviour

1. The object displays particles marking it as haunted
2. It behaves like a normal object until the body gets near
3. Once the body is close enough, it **automatically triggers** toward the body
4. After triggering, it is no longer haunted

So haunting is a **fire-and-forget trap**: it costs you a charge but not your
presence, and it fires exactly once.

## Why it matters

[[Object System|Possessing]] an object pins a ghost in place. Haunting is the
counter to that — it lets one ghost arm a region and then leave to do something
else. It is the only way a ghost threatens two places at once.

## Who creates them

The **Poltergeist** (see [[Ghost Role Catalog]]):

- **Haunt Object** — spend 1 charge to haunt the nearest object for 30 seconds.
  Regains 1 charge every 10 seconds, max 3.
- **Secondary** — haunt *all* nearby objects for 5 seconds, at a [[Sanity System|Sanity]] cost.
- **Passive** — haunted objects do not tick down their haunted timer while near a
  Poltergeist, so the Poltergeist can hold a trap field indefinitely by standing in it.

## Counterplay

- The particle effect is a visible tell — a haunted object is readable before it fires
- The Medium's Sense reveals all haunted objects on the map for 3 seconds
- A [[Combat and Dodge|dodge]] blocks the trigger like any other attack

Related: [[Object System]], [[Vision and Information]]
