---
tags: [mayhem-manor, decisions, ai-generated]
source: Open Design Questions, answered by the designer 2026-09-28
status: derived
---

# Resolved Questions

Design calls made on **2026-09-28**, in answer to [[Open Design Questions]].
Fourteen of the seventeen questions raised there are now settled.

Each entry keeps the **answer verbatim** as the record of what was decided, and links
to the note that now carries it. Where these notes and this page ever disagree, this
page is the source.

> [!note] Not yet in the vault
> These decisions were written into `ai/notes/`. They are not yet reflected in
> `obsidian-vault/`, which remains the hand-authored canon — see the note at the
> bottom of this page.

---

## Q1 — How does a ghost regain Sanity?

> The sanity bar is the same for body and ghost states. Each player has their own
> bar/value. After a player loses control of the body they will be set back to 100
> sanity. Ghosts gain 1 sanity every second to the max sanity which is 100 sanity.
> Ghosts and Body start at 100 sanity at the beginning or the game.

→ [[Sanity System]], [[Body Ejection]], [[Player States]]

**Consequences:** one bar, not two. The GDD's "spend now or save for the body"
tension survives, because you carry your ghost Sanity into the body — but ejection
refunds you to full, so spending costs you the *length of your next turn*, never your
long-term economy.

---

## Q2 — Do collected fragments persist through ejection?

> Yes, after a player has collected a fragment they will keep it for the rest of the
> game.

→ [[Memory Fragment System]], [[Body Ejection]]

**Consequences:** the match is monotonic. Every possession anyone wins is banked, so
match length is bounded and nobody is ever set backwards.

---

## Q3 — Are Body Role and Ghost Role chosen separately?

> Yes, at the lobby menu the player will select what roles they want. They keep the
> same body role every time they are the body and players keep the same ghost role
> every time they are a ghost. Multiple players can choose the same role. Roles are
> locked in per game.

→ [[Lobby and Match Settings]], [[Body Role Catalog]], [[Ghost Role Catalog]]

---

## Q4 — What is a ghost's Possess range?

> Being close to it or touching.

→ [[Object System]], [[Player States]]

**Consequences:** contact range. Picking the wrong piece of furniture costs a full
walk to fix.

---

## Q5 — The escape channel

> The channeling is just supposed to be for fun and build up Honestly removing the
> channeling would be fine. Just have the player win when they reach the door with
> all of their fragments.

→ [[Escape System]], [[Game Mode Catalog]], [[Source Conflicts]]

**Consequences:** the channel is **cut**. Touching the door with a full set wins.
This also deletes the door-camping problem, and resolves the three-way conflict over
what wins Classic Mode.

---

## Q6 — Does the damage race have a HUD?

> There should be a UI element that shows who is leading in damage (going to be the
> next body) and the next couple of player running up.

→ [[Controls and HUD]], [[Body Possession System]]

**Consequences:** succession becomes playable rather than a hidden tally, and gives
a leading ghost a reason to stop firing and bank Sanity for the turn they are about
to inherit.

---

## Q7 — Object contention

> It should be first come first serve. You can not push someone out of an object as
> a ghost.

→ [[Object System]], [[Manor Design]]

**Consequences:** room object-density is a hard cap on how many ghosts can contest a
space. The only forced removal in the game remains the Paranormal Investigator's
Exorcise.

---

## Q10 — Fragment count

> the number of fragments per player is a game rule that can be set and changed in
> the lobby under difficulty settings.

→ [[Lobby and Match Settings]], [[Memory Fragment System]]

---

## Q10b — Fragment placement

> The fragments are placed randomly 1 per room to the set number of fragments for
> the game.

→ [[Memory Fragment System]], [[Manor Design]], [[Lobby and Match Settings]]

**Consequences:** randomized every match, so no ambush spot can be memorized between
games. No room ever holds two of your fragments, so the objective is a **tour** and
the body is permanently in transit. And **room count hard-caps the fragment slider** —
a manor with 8 rooms cannot run a 10-fragment match, which makes room count a balance
number rather than a scale one.

---

## Q11 — Catch-up / lockout

> I think that for every body exchange that happens you should get +1 more sanity
> per second. This extra gets reset after the player becomes the next body.

→ [[Sanity System]], [[Balance Concerns]]

**Consequences:** regen rate is *1 + E*/sec, where E is exchanges sat out. A player
losing the race repeatedly gets richer faster until they can afford to win it back.

---

## Q12 — Player count scaling

> These will have changeable settings in the lobby so that the players can customize
> their difficulty. There will be presets for difficulty for player's convienence too.

→ [[Lobby and Match Settings]]

**Consequences:** the game does not auto-scale — it hands the dials to the players.
That makes the **default preset** the balance pass most groups will ever experience.

---

## Q13 — Mirror network rules

> Ghosts can possess a single object at a time. The links are fixed and identified
> based on color (ie red mirror goes to other red mirror). Also If a mirror is
> possessed I want it to send the body to a random other mirror instead of
> preventing use of the mirror.

→ [[Object Catalog]], [[Object System]], [[Manor Design]]

**Consequences:** the Mirror's ability changes from **denial** to **scramble**. Fixed
colour-coded links make the network learnable, which is what gives a corrupted mirror
its sting. One object per ghost also becomes a general rule, not just a mirror rule.

---

## Q14 — Dust particle stakes

> It gives the body information on where to avoid so that they might not get hit.

→ [[Vision and Information]]

**Consequences:** dust is a map-reading tell, not a targeting one — and it makes
run-vs-walk a real decision, since running claims contested furniture first but
advertises your heading.

---

## Q17 — Mirror scramble: passive or activated?

> The mirror just needs to be possessed to cause the random teleportation if used.
> The mirror will also have a visual change if being possessed.

→ [[Object Catalog]], [[Vision and Information]], [[Manor Design]]

**Consequences:** a pure passive — the Mirror becomes the only object in the game with
**no ability at all**; the ghost's entire contribution is occupying it. And because
the tell is visible, the object functions as **deterrence** rather than a trap: an
attentive body sees the compromised mirror and routes around it, so the scramble only
fires on the inattentive or on someone who decides the long way round costs more.

That is the clearest expression of the design's stated goal — *prediction rather than
unavoidable damage* — but it also makes the Mirror a candidate for being too weak
rather than too strong. See [[Balance Concerns]].

---

## Promoting these into the vault

`obsidian-vault/` is the hand-authored canon and has **not** been edited. The notes
most out of date with the decisions above are:

| File | What is now stale |
| --- | --- |
| `Sanity.md` | No regen, no starting value, no cap, no reset-on-ejection, no catch-up |
| `Memory Fragments.md` | Does not state that fragments are permanent, that count is a lobby setting, or that placement is random at one per room |
| `Game Modes.md` | Classic's win condition — needs "and reach the front door" |
| `Object.md` → Mirror | Still the old denial ability. It is now a passive scramble with a visual tell and no ability at all |
| `Body Roles.md` / `Ghost Roles.md` | No mention of lobby selection or locking |
| `Ghost.md` | Does not mention one-object-per-ghost, contact range, or what dust is for |

Related: [[Open Design Questions]], [[Source Conflicts]]
