---
tags: [mayhem-manor, production, ai-generated]
source: read from ai/godot-prototype/ on 2026-12-31
status: record
---

# Implementation Status

> [!info] Start here
> The one note that says what **actually exists in code**, as opposed to what is
> designed. Everything else in this vault describes the game; this describes the
> build. Where the two disagree, see [[#Where the build diverges from these notes]].
>
> `status: record` — this note is neither a reorganisation of the design docs nor
> analysis of them. It is a factual account of `ai/godot-prototype/`, and it goes
> stale the moment the code changes.

All of it lives in **`ai/godot-prototype/`** — a standalone Godot 4 project, still
untouched by and separate from `godot-project/`. 53 scripts, ~11,700 lines.

---

## Running it

```bash
godot --path ai/godot-prototype                                   # play
godot --headless --path ai/godot-prototype --import               # FIRST RUN ONLY
godot --headless --path ai/godot-prototype scenes/selftest.tscn   # 63 rule checks
godot --headless --path ai/godot-prototype scenes/maptest.tscn    # 78 checks: every map, every object
godot --headless --path ai/godot-prototype scenes/viewtest.tscn   # 30 checks on who may see and hear what
```

> [!warning] A fresh checkout must be imported once
> `.godot/` is gitignored, so on a clean clone the global class cache does not
> exist and `--headless` will not build one by itself. Every `class_name` then
> resolves as "not declared" and the self-test **hangs instead of failing**. The
> `--import` pass above fixes it; opening the project in the editor once does the
> same. This costs an hour if you do not know it.

Networking test — two processes, host first:

```bash
NET_ROLE=host   godot --headless --path ai/godot-prototype scenes/nettest.tscn &
NET_ROLE=client godot --headless --path ai/godot-prototype scenes/nettest.tscn
```

---

## What is built

### The loop
The original cut from [[Prototype Scope Proposal]], unchanged and still the core:
one Sanity bar per player, body drain, ghost regen, ejection refund to 100,
carry-in, succession by most damage with nearest-ghost as tiebreak,
[[Combat and Dodge|dodge]] with both cooldown outcomes, contact-range possession,
and the damage-race HUD.

### Presentation — 3D, third person
Ported from the original 2D build. The simulation is strictly 2.5D: everything is
on the XZ plane, every logic node's origin sits on the floor at `y = 0`, and only
meshes are lifted — so a distance check is still a flat floor measurement and the
design rules ported without reinterpretation.

- **Units**: `S = 0.025` converts the 2D build's playtested pixel values to metres.
  The 1600×900 room became a **40 × 22.5 m** manor floor. Numbers in `tuning.gd`
  are still written as `250.0 * S` so they stay greppable against these notes.
- **Camera**: third person whenever one player owns the screen (solo, online). A
  shared screen keeps the overhead view, tilted 24° at 31 m. Each player can switch
  their own screen to **first person** (`V`, or in Settings); it is off by default.
  Untested question: whether the body is harder to play without seeing behind it.
- **Through walls**: ghosts see the body and each other glowing through walls, as
  [[Vision and Information]] has it. The body sees no ghosts, so gets no glow.
- **Art** is modelled in code with one stylised shader: 34 dressed rooms over three maps, an outfit
  per Body Role and a shape per Ghost Role. No imported models or textures.
- **Sound** is synthesised by `tools/make_audio.mjs`: two themes, rain, 49 effects.
  The body hears furniture creak when it is possessed, never the ghost itself.

### Bots
One to seven NPC players at three difficulties, for solo playtests. They are input
devices, so every rule applies to them, and as the body they are told only what a
body may know. `scenes/botsim.tscn` plays them against each other and reports
possession length, hits and stuck matches.

### Maps
Three, chosen in the solo card or the lobby and described as data in `scripts/maps.gd`:
**The Old Manor** (10 areas), **The Nursery Wing** (11 areas: two passages with rooms
strung between them, seven dolls) and **The Cellars** (13 areas: a ring of tunnels round a
wine vault, eight barrels). The two new ones are AI-designed to the rules in
[[Manor Design]]; nobody has playtested them.

### Objects
All 16 in [[Object Catalog]] are built, each used by the bots and synced online.
Cooldowns, durations and use counts are the catalog's. Damage, speed and range are not
specified there, so every one of those is a GUESS in `tuning.gd`. Choices the notes leave
open, decided for the build:

- Walking objects (Doll, Candle, Painting) and the Barrel **stay where they stop**.
- A Painting blocks the way only once it has been taken off its wall; three shoves break it.
- Dodging lets the body roll past an open portal, and a teleport cannot repeat for 1.6 s.
- The Piano's shockwave is a ring that travels, so it can be dodged, and walls stop it.
- Mirror pairs are shown by colour on the corner map, to the body as well as the ghosts.

### The Old Manor — a floor plan, not an arena
[[Manor Design]] realised as 10 areas: Library, Dining Room, Study, Conservatory,
**the Gallery** (the central corridor), Kitchen, Scullery, Entrance Hall, Drawing
Room, Billiard Room.

The layout rule: a trap only threatens the body if the body has to walk past it.
Corridors are lined; rooms have their middles taken up by static furniture (dining
table, billiard table, kitchen island, staircase) so crossing one means hugging a
wall, and the walls are where the furniture stands. Every room has at least two
exits, mostly enfilade doors, so chases have somewhere to go.

**36 possessables**, at least one of every type. The Nursery Wing has 43 and the Cellars 48.

Static furniture is a separate, non-possessable category whose **height is
load-bearing**: books fly at `PROJECTILE_Y`, so a table stops them and becomes
cover while a low sofa blocks the body and lets them pass over.

### Menus
Main menu (Play against bots / Share this screen / Play online / Settings / Quit), an in-match pause
menu on `Esc` or gamepad Start, and a settings screen.

**Settings are mostly the balance knobs**, after movement speed (0.75x since the
designer found the first build too fast), game speed, first-person view, volume, look sensitivity, camera
distance and lamp shadows. They are backed by `static var` in `tuning.gd`, persisted to `user://settings.cfg`: body drain, ghost
regen, missed-dodge cooldown, clock slow factor, body time to win, catch-up regen,
camera tilt, camera height, fullscreen. Each row says what it does to a match and
whether the number is GDD or GUESS, and shows what it was once you move it. Reset
reads the values compiled into `tuning.gd` rather than a second copy, so it cannot
drift from these notes.

### Online multiplayer
ENet over **UDP port 7717**, up to **8 players**, one per machine.

**The host is authoritative and also plays.** Clients simulate nothing — they send
input up and draw snapshots at 20 Hz.

That is not an arbitrary choice. [[Vision and Information]] requires the body to see
no ghosts, and [[Technical Design]] names the failure: the server "must not send
ghost positions to the body's client at all (or they can be datamined)". So the
filtering happens **when the packet is built**, not when the frame is drawn:

| | to a ghost's client | to the body's client |
| --- | --- | --- |
| Ghost positions | yes | **no** |
| Who is inside a haunted object | yes | **no** — only *that* something is |
| Dust from running ghosts | yes | yes — the body's only read |
| Sanity, damage race, standings | yes | yes — the HUD needs them |
| A player's memory fragments | **only to that player** | only to that player |

There is nothing in a client's memory to datamine, because it was never sent.

### Lobby
[[Lobby and Match Settings]] realised. Replicates live: player list, each player's
locked role pair, ready state, and the host's match rules.

- **Both roles per player, locked for the match**, persistent across possessions,
  duplicates allowed, and everyone can see everyone's pair — which is the point.
- **Who starts with the body**, or Random.
- **Game mode**, and for Fragments how many each. The count stops at the manor's
  room count, and the lobby **says so in words** rather than silently clamping,
  as [[Lobby and Match Settings]] asks.

### Roles
All 9 from [[Body Role Catalog]] and [[Ghost Role Catalog]], selectable and locked.
The notes say what each role is *for* but give **no numbers**, so every modifier is
a GUESS and deliberately small — a role should colour how you play, and nothing is
tuned enough yet for one to decide a match. Modifiers cover move speed, regen,
drain, possession range, dodge cooldown, dodge i-frames, damage and dust.

Two carry known holes from the catalogs and are marked `(!)` in the lobby: the
**Banshee** is a placeholder, and the **Paranormal Investigator** has no miss
penalty defined (see [[Balance Concerns]]).

### Game modes
Two of the six in [[Game Mode Catalog]]:

- **King of the Hill** — hold the body for a cumulative 60 s. ⚠️ This is the
  catalog's *Timed* / "longest time with body" scoring, **not** its King Of The
  Hill, which additionally requires surviving *without being hit* and lays a
  damaging trail behind the body. That variant is not built; the name in the lobby
  follows the designer's own wording for it.
- **Memory Fragments** — the catalog's *Classic*. Own set per player, placed one
  per room, visible only to the owner, collectable only while holding the body,
  permanent across ejection. Collect the set and the front door in the Entrance
  Hall ends the match on touch ([[Escape System]]).

---

## Where the build diverges from these notes

| Note says | Build does | Why |
| --- | --- | --- |
| [[Game Mode Catalog]]: King Of The Hill = survive *without being hit*, plus a damaging trail | Cumulative body time | The existing win condition already matched the designer's description of what they wanted. The trail is unbuilt. |
| [[Manor Design]]: mirrors, painting portals | Not built | Body-only fast travel is a whole traversal layer; the floor plan works without it. |
| [[Lobby and Match Settings]]: difficulty **presets**, player-count scaling | Raw knobs only | The note itself says the presets *are* the balance pass most groups see — worth doing, but after the numbers settle. |
| Roles described by behaviour (Shriek, Lullaby, "sees haunted objects") | Numeric modifiers | No numbers exist in the notes, and two roles are explicitly incomplete. |

---

## What is verified

- **60 rule checks** (`scenes/selftest.tscn`, offline, headless). Covers the Sanity
  economy, succession, carry-in, dodge asymmetry, possession rules, the Clock's
  time scaling, door rules, the shelf magazine, role modifiers, and two checks that
  guard the floor plan itself: that no room is left without something possessable,
  and that a **body-sized probe can reach every room with all four doors shut**.
- **23 networking checks** across two real processes (`scenes/nettest.tscn`): lobby
  replication, role sync, match start, a client's input driving its player on the
  host, and — the important ones — that the body's client is **not** sent ghost
  positions, cannot name who is inside a haunted object, and receives only its own
  fragment set.

---

## Not built

- Steam friend invites — see [[#The Steam seam]].
- The other 4 [[Game Mode Catalog|modes]].
- [[Haunted Objects|Haunting]] tiers and the Daylight Timer.
- Reconnection and host migration. **If the host drops, the match ends.**
- Catch-up regen is implemented but **off** by default, as the scope proposal asks.

### The Steam seam

`Net.make_peer()` in `scripts/net.gd` is the only thing that changes. GodotSteam's
`SteamMultiplayerPeer` implements the same `MultiplayerPeer` interface the
high-level RPCs sit on, so hosting becomes `peer.create_host(0)` alongside
`Steam.createLobby`, and joining becomes `peer.create_client(host_steam_id, 0)`
driven by the lobby id from Steam's join-game callback. Nothing above that line
moves.

What it needs that the project does not have: the GodotSteam GDExtension built
against this Godot version (4.7 is very new — check a build exists), a
`steam_appid.txt` (480, Spacewar, for development), the Steam client running, and
**two Steam accounts** to exercise an invite at all. It was left out rather than
written blind against an API that could not be run.

Until then, joining is by address: same LAN uses the address the lobby prints;
across the internet needs Tailscale/ZeroTier or a UDP 7717 port forward.

---

## If you are picking this up next

The prototype's original question — *is the body ↔ ghost rotation fun once the
Sanity economy cycles?* — is now answerable **properly**, because online play
restores the information asymmetry that a shared screen destroyed. That is the
thing to do before adding content.

Likely next moves, roughly in order of what the design is blocked on:

1. **Play it online with 4+ people and move the knobs.** The settings screen exists
   precisely so this does not need a code change. `BODY_PASSIVE_DRAIN` sets
   possession length more than anything else; `DODGE_CD_MISSED` is the argument
   [[Balance Concerns]] already wants to have.
2. **Listen to it.** The sound was checked by measurement only, never by ear.
3. **Difficulty presets** — the note argues the default preset matters more than
   the range of the sliders.
4. **Steam**, when you can test invites with two accounts.
5. Reconnection / host migration, before anyone plays a long match.

Related: [[Technical Design]], [[Development Roadmap]], [[Prototype Scope Proposal]]
