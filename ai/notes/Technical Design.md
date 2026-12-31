---
tags: [mayhem-manor, production, ai-generated]
source: README.md (§19), godot-project/, Open Design Questions answers (2026-09-28)
status: derived
---

# Technical Design

## Engine

**Godot.** The main project lives at `godot-project/mayhem-manor-godot/`.

Current state: `scenes/main.tscn` (a placeholder Play/Quit menu) and `scenes/map.tscn`
(empty) exist as stubs. There are no GDScript files in it yet.

> [!note] A separate loop prototype exists
> `ai/godot-prototype/` is a standalone Godot 4 project implementing the cut in
> [[Prototype Scope Proposal]] — the [[Sanity System|Sanity]] cycle,
> [[Body Possession System|succession]], the damage-race HUD,
> [[Combat and Dodge|dodge]] and four objects. It has since grown to three maps, all
> sixteen catalog objects, bots and online play: see [[Implementation Status]].
>
> It does **not** share code with the main project, so nothing there is committed to
> by it. Treat it as a question being answered, not as the start of the codebase.

## Camera and dimensionality

**3D, third person.** The designer asked for this on 2026-12-31, replacing the fixed
top-down camera decided on 2026-10-02. A screen shared by several players still uses an
overhead view, because there is no one player to follow.

The [[Prototype Scope Proposal|loop prototype]] is built this way. It keeps the
simulation strictly 2.5D — everything moves on the XZ plane and every logic node's
origin sits on the floor — so distances stay flat floor measurements and the rules in
these notes port without reinterpretation. Height is presentation only.

What the change means for the design:

- The overhead view gave everyone the whole map for free. In third person that has to be
  given back on purpose: **any player you are entitled to see anywhere on the map glows
  through walls**, and there is a floor plan in the corner. For ghosts that covers the
  body and other ghosts; the body is entitled to none of it.
- [[Vision and Information|The body's inference game]] gets harder and better: it can be
  crept up on from behind, so sound and glowing eyes now carry weight that dust used to
  carry alone.

## Platforms

PC and Console.

## Networking — decided and built

> [!success] Implemented
> **Godot high-level multiplayer over ENet**, host-authoritative, up to 8 players.
> Steam Networking remains the intended production transport and is one function
> away — `Net.make_peer()` — because `SteamMultiplayerPeer` implements the same
> interface. See [[Implementation Status]].

The requirements below were the reason for picking host-authority with per-client
filtering; the build satisfies the first two outright, and the rest partially:

- ✅ **Per-client visibility** — enforced when the snapshot is built, so the body's
  client is never *sent* ghost positions, who is inside a haunted object, or anyone
  else's fragments. Verified by the two-process networking test.
- ✅ **Authoritative Sanity** — the host owns every bar and the damage tally, and
  broadcasts the standings.
- ✅ **State handoff** — ejection moves control of one entity between peers.
- ✅ **Per-match, per-player fragment layouts** — generated host-side from one
  lobby seed; each client is told only its own.
- ✅ **Lobby-configured rules** — replicated to every peer before the match starts.
- ⬜ **Persistent per-player progress** survives possession changes in-match, but
  nothing persists across matches.
- ⬜ **2–8 players with many simultaneous physics objects** — the ceiling is 8, but
  it has only been exercised with 2.

Candidates originally listed:
- Godot high-level multiplayer ← chosen
- Steam Networking ← still the goal for shipping

Reference material collected in `README.md`:
- [Steam multiplayer in Godot](https://www.youtube.com/watch?v=rQ9mDxvuoeA)
- [High Level Multiplayer](https://www.youtube.com/watch?v=YnfsyZJRsL8)
- [Godot tutorial playlist](https://www.youtube.com/watch?v=q7wlSvt0JIc&list=PL4cUxeGkcC9iHCXBpxbdsOByZ55Ez4bgF)

### What the design demands of the network layer

This is not an incidental decision — the core mechanics are networking problems:

- **Per-client visibility.** [[Vision and Information|Ghosts and the body see
  different worlds]], and [[Memory Fragment System|fragments are per-player]]. The
  server cannot broadcast one shared view; it must filter state per client, and must
  not send ghost positions to the body's client at all (or they can be datamined).
- **Authoritative Sanity.** [[Body Possession System|Succession]] depends on
  per-ghost damage totals. That tally decides the match and must be server-owned —
  and it is now also **broadcast back**, since the standings appear on every ghost's
  [[Controls and HUD|HUD]]. Every player's Sanity value, regen rate and catch-up
  counter is server state.
- **Persistent per-player progress.** [[Memory Fragment System|Fragments]] are
  permanent for the match and survive every possession change, so fragment state
  belongs to the *player*, not to the body entity that happens to be carrying them.
- **Per-match, per-player fragment layouts.** Placement is randomized each match at
  one fragment per room, *per player* — so the server generates and owns N distinct
  layouts, and each client may only be told its own, plus the current body's. Leaking
  the full set to every client hands ghosts information the design does not give them.
- **Lobby-configured rules.** Fragment counts and difficulty scaling are
  [[Lobby and Match Settings|player-set]], so match rules have to be replicated to
  every client at match start rather than compiled in.
- **State handoff.** [[Body Ejection|Ejection]] hands control of one entity between
  clients mid-match — ownership transfer, not spawning.
- **2–8 players** with many simultaneously active physics objects.

## Physics — prototyped

Nearly every object lunges, rolls, or throws projectiles, and the Clock slows
*everything* in a radius including projectiles. Time scaling within a region is worth
prototyping early since it constrains how projectiles can be implemented.

> [!success] Answered
> The Clock was built first for exactly this reason. Region time scaling works by
> folding a per-position scale into each entity's own delta, and into velocity
> before `move_and_slide` for the body. The constraint it imposes is real: every
> projectile must advance itself by a scaled delta rather than by physics, which is
> why `book.gd` moves by hand. The Clock is deliberately not slowed by its own aura,
> or it could never switch the field off again.

## Audio middleware — TBD

## Analytics — TBD

Related: [[Development Roadmap]]
