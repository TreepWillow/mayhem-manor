---
tags: [mayhem-manor, analysis, ai-generated]
source: derived from README.md §21, Open Design Questions answers (2026-09-28)
status: analysis
---

# Prototype Scope Proposal

> [!warning] Analysis, not design
> A suggestion, not a plan of record. The official list is in
> [[Development Roadmap]].

> [!success] Built, and since exceeded
> This cut was implemented as `ai/godot-prototype/` — a standalone, playable Godot 4
> project with a headless self-test asserting the rules below.
>
> The build has since grown past this proposal: it is third-person 3D, has a ten-room
> manor, menus, bots, sound, **online multiplayer with a lobby**, all nine roles as balance
> knobs, and memory fragments as a second game mode. The "deliberately not built"
> list further down is therefore **out of date** — read
> **[[Implementation Status]]** for what actually exists.

## The one question a prototype should answer

> Is the body ↔ ghost rotation fun when the [[Sanity System|Sanity]] economy
> actually cycles?

Nothing else matters yet. If that loop is not fun, no quantity of objects or roles
will save it — and if it is fun, the content is easy to add.

**This is now buildable.** The economy has concrete numbers as of 2026-09-28 —
0–100, 1/sec ghost regen, reset to 100 on ejection, carry your pool into the body —
so the loop can be implemented and felt rather than guessed at. See
[[Resolved Questions]].

## Suggested cut

Even tighter than the roadmap's prototype list:

**Include**
- One room
- 2 players locally, or 2 networked
- Body state, Ghost state, Possess/release at contact range
- Sanity: body drain, ghost regen, object damage, ejection + reset, succession
- The [[Controls and HUD|damage race standings]] readout — succession is not
  playable without it, even in a 2-player test
- [[Combat and Dodge|Dodge]] with both cooldown outcomes
- **Four objects**, each a different verb:

| Object | Verb it tests |
| --- | --- |
| Box | Melee burst / telegraph reading |
| Door | Terrain control and route denial |
| Bookshelf | Ranged chip damage + a one-shot blocker |
| Clock | Area control and the time-scaling tech risk |

**Exclude**
- All [[Body Role Catalog|Body Roles]] and [[Ghost Role Catalog|Ghost Roles]] —
  roles are modifiers on a loop that does not exist yet
- [[Lobby and Match Settings|Lobby settings and presets]] — hard-code the defaults,
  tune them in code
- Catch-up regen — it is a *fix* for a lockout problem you cannot observe at 2
  players. Ship flat 1/sec first, then add *+1 per exchange* once matches are big
  enough for lockout to be real
- [[Memory Fragment System|Memory fragments]] and the [[Escape System|escape]] —
  substitute a simple "survive N seconds as the body" score
- The other 14 [[Object Catalog|objects]]
- All [[Game Mode Catalog|game modes]] beyond the default
- [[Haunted Objects|Haunting]]

## Why roles come last

Roles are balance knobs on a core loop. Tuning the Little Girl's stealth uptime is
meaningless until you know how long a body survives on average — which only
playtesting the base loop can tell you.

## Why the Clock is in the list

It is the one object that is also a **technical** question. Region-based time scaling
affecting players, objects and projectiles constrains how projectiles can be
implemented (see [[Technical Design]]). Finding that out in week one is cheaper than
in month six.

## Deprioritize

**Ghost Hunt mode** is a genuinely different game — asymmetric 1-vs-many, a visible
target, capture instead of Sanity, no rotation. It shares assets with Mayhem Manor
and almost nothing else. Shelve it until the base loop is proven.

Related: [[Development Roadmap]], [[Balance Concerns]]
