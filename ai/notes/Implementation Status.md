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
godot --headless --path ai/godot-prototype scenes/maptest.tscn    # 98 checks: every map, every object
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
on the XZ plane, every logic node's origin sits on the floor of its storey, and only
meshes are lifted — so a distance check is still a flat floor measurement and the
design rules ported without reinterpretation.

- **Units**: `S = 0.025` converts the 2D build's playtested pixel values to metres.
  The 1600×900 room became a **40 × 22.5 m** manor floor. Numbers in `tuning.gd`
  are still written as `250.0 * S` so they stay greppable against these notes.
- **Camera**: third person whenever one player owns the screen (solo, online). A
  shared screen keeps the overhead view, tilted 24° at 31 m. Each player can switch
  their own screen to **first person** (`V`, or in Settings); it is off by default.
  The same key goes on to **bird's eye** (designer, 2026-12-31): your floor from above
  with the roof off. So that it does not give the body an advantage, furniture in another
  room does not show the body that it is haunted; ghosts never show in any view.
  Untested question: whether the body is harder to play without seeing behind it.
- **Through walls**: ghosts see the body and each other glowing through walls, as
  [[Vision and Information]] has it. The body sees no ghosts, so gets no glow.
- **Art** is modelled in code with one stylised shader: 74 dressed rooms over four maps, an outfit
  per Body Role and a shape per Ghost Role. No imported models or textures.
- **Sound** is synthesised by `tools/make_audio.mjs`: two themes, rain, 49 effects.
  The body hears furniture creak when it is possessed, never the ghost itself.

### Bots
One to seven NPC players at three difficulties, for solo playtests. They are input
devices, so every rule applies to them, and as the body they are told only what a
body may know. `scenes/botsim.tscn` plays them against each other and reports
possession length, hits and stuck matches.

### Ghost abilities
The two abilities of each Ghost Role in [[Ghost Role Catalog]] work on the primary and
secondary buttons while a ghost is not inside anything (`scripts/ghost_power.gd`). The
bots use them. Cooldowns, charges and the 30 s and 5 s haunts are the designer's; every
cost, range, damage and duration below is a GUESS.

- **Shade**: *Teleport* to where you point, up to 14 m, 3 s. *Shadow Clone*, 10 Sanity,
  5 s: wanders for 20 s, rises up for half a second when it finds the body, strikes once.
  Walks slowly, leaves no dust unless near the body, and loses 2 Sanity/s there.
- **Poltergeist**: *Haunt* the nearest object, 3 charges, one back every 10 s. *Haunt all
  near*, 25 Sanity, 10 s. Haunted objects go off once by themselves when the body comes
  near, at 85% damage, credited to whoever haunted them. Haunts do not run down near any
  Poltergeist. A haunted Mirror scrambles once.
- **Wraith**: *Chase*, 1.6x speed for 2.5 s; no cooldown was written, so 8 s. *Manifest*,
  20 Sanity, 15 s: visible to all and slow for 3 s, then a blast. If the body's dodge blocks
  one of its attacks, its next hit is 1.5x.
- **Banshee**: Shriek and Lullaby are names with no effects, so nothing is built. Until
  they are written it is slightly faster and hits harder.

Read narrowly: "immune to detection" for the Shade covers dust only, because the body has no
detecting abilities yet. Furniture with a Shade inside still shows that somebody is in there.

### Maps
Four, chosen in the solo card or the lobby and described as data in `scripts/maps.gd`:
**The Old Manor** (10 areas), **The Nursery Wing** (11 areas: two passages with rooms
strung between them, seven dolls) and **The Cellars** (13 areas: a ring of tunnels round a
wine vault, eight barrels), and **The Great House**, below. The three new ones are AI-designed to the rules in
[[Manor Design]]; nobody has playtested them.

### The Great House — four floors
Asked for by the designer on 2026-12-31 ("a really big map with multiple floors"): 40 rooms
on four storeys (cellars, ground, first, attic), each the size of a whole earlier map,
**214 possessables**, five mirror pairs that mostly join different floors. Decided for the build:

- The body uses **six staircases**, two between each pair of floors. The Great Hall's is the middle.
- Ghosts **float through ceilings** (`E` up, `Q` down), or use the stairs.
- **Nothing reaches from one floor to another**: no attack, possession, dust or haunting.
- The corner map shows the floor you are on; others are marked faintly with an arrow.
- Not offered when sharing one screen, since one camera cannot look down on four floors.
- Bots took 132-701 s over full matches in it (3 to 8 players), and none got stuck. No person has
  playtested it. With few players it may be too big: ghosts spend about a quarter of their
  time travelling.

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
- **Ghosts use mirrors too** (designer, 2026-12-31), by drifting into the glass. This replaces
  "body-only fast travel" in [[Manor Design]]. The body is not shown or told.
- The Lamp (4) and a Painting's portal (6) now do a little damage, so that using them counts
  towards who takes the body next.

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

### How a match starts
Asked for by the designer on 2026-12-31:

- **Look round**: 45 s (a GUESS, in Settings, 0 turns it off) in which everybody can move, possess
  and change floors. No damage, drain, score or memories, and no attacks; a Shade's Teleport and a
  Wraith's Chase work because they only move you. Whoever has the body first walks about as
  the body. Everyone stays where they are when it ends, so a spot picked early counts.
- **Tutorial**: on the main menu. Eleven steps against one obedient player (`scripts/tutorial.gd`).
- **Ability buttons**: three fixed places (Space, first, second), each with its name, what it does,
  and why it is dim when it is. Movement keys went to the corner, and `H` hides them.

### Used-up furniture returns
Asked for by the designer on 2026-12-31. 30 s after it is used up or broken (Settings, 0 = never):

- Candles, Dishes and broken Paintings are built again where the floor plan has them.
- Windows mend, and an empty Bookshelf or Dresser is restocked. A toppled one falls to bits
  and a new one stands against the wall.
- A broken Door is back on its hinges, standing open.
- Nothing appears on top of the body: it waits until the body has moved off.

Clocks no longer tick, and the countdown's ticks are much quieter.

### Menus
Main menu (Play against bots / Share this screen / Play online / Tutorial / Settings / Quit), an in-match pause
menu on `Esc` or gamepad Start, and a settings screen.

**Settings are mostly the balance knobs**, after movement speed (0.75x since the
designer found the first build too fast), game speed, view, volume, look sensitivity, camera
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

**Through Steam**: a friends-only Steam lobby, joined from a list or an invite, with
Steam carrying the traffic (GodotSteam 4.24, test app 480). Joining by address still
works without Steam. Tested against a stand-in; **not yet played between two accounts**.

**Match rules are the host's.** Speeds, drain, regen and the rest are locked for guests,
who see the host's numbers. If somebody leaves mid-match the body never goes to them; if
the host leaves, everyone returns to the menu.

**Ghost speed** (designer, 2026-12-31): a ghost now drifts 10% faster than the body runs;
it was 30% slower. Rushing was then made a real dash (also the designer): 73% faster than
drifting, 90% faster than the body runs; it was 20% and 32%. It still leaves dust. A Shade's
clone keeps the speed it had.

**After a match** the host can start another at once or bring everybody back to the lobby,
and the Steam lobby opens to friends again. The host can seat **NPC ghosts** in empty places,
choose their temper, and say whether they may ever take the body.

**A guest's screen** (`scripts/net_view.gd`): their own ghost or body moves at once and the
host corrects it; everything else plays back evenly a few hundredths of a second late. A hit
on a guest waits for as long as their screen is behind, so a dodge that was in time for them
counts. On a pretend 40 ms line, key to movement went from 215 ms to 32 ms and unevenness of
movement from about 40% to 9%.

### Balance
From several hundred bot matches (`tools/balance.py`); no substitute for people.

- Ghost Roles deal between 84% and 108% of the average damage, Body Roles hold the body
  between 95% and 107% of the average time.
- Body time to win is 90 s (was 60). Matches run about 2.5 minutes with 2 players to 7 with 8.
- Each hit is worth a little less with more than three ghosts and a little more with fewer.
- The Piano could never hurt anyone: its own case blocked its shockwave. Fixed.
- Memory Fragments: eight each by default, and each takes 2 s beside it to recover. Instant
  pickup ended a match in 45 s. "Time to recover a memory" in Settings turns it back to 0.

### Roles
All 9 from [[Body Role Catalog]] and [[Ghost Role Catalog]], selectable and locked. Ghost
Roles have abilities, above. Body Roles still have only modifiers, and every modifier is
a GUESS and deliberately small — a role should colour how you play, and nothing is
tuned enough yet for one to decide a match. Modifiers cover move speed, regen,
drain, possession range, dodge cooldown, dodge i-frames, damage and dust.

Two carry known holes from the catalogs and are marked `(!)` in the lobby: the
**Banshee** is a placeholder, and the **Paranormal Investigator** has no miss
penalty defined (see [[Balance Concerns]]).

### Game modes
Two of the six in [[Game Mode Catalog]]:

- **King of the Hill** — hold the body for a cumulative 90 s. ⚠️ This is the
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
| [[Lobby and Match Settings]]: difficulty **presets**, player-count scaling | Raw knobs only | The note itself says the presets *are* the balance pass most groups see — worth doing, but after the numbers settle. |
| Body Roles described by behaviour ("sees haunted objects") | Numeric modifiers | Only the Ghost Roles' abilities have been asked for so far. |

---

## What is verified

- **73 rule checks** (`scenes/selftest.tscn`, offline, headless). Covers the Sanity
  economy, succession, carry-in, dodge asymmetry, possession rules, the Clock's
  time scaling, door rules, the shelf magazine, role modifiers, and two checks that
  guard the floor plan itself: that no room is left without something possessable,
  and that a **body-sized probe can reach every room with all four doors shut**.
- **39 networking checks** across two real processes (`scenes/nettest.tscn`): lobby
  replication, role sync, match start, a client's input driving its player on the
  host, and — the important ones — that the body's client is **not** sent ghost
  positions, cannot name who is inside a haunted object, and receives only its own
  fragment set.

---

## Not built

- The other 4 [[Game Mode Catalog|modes]].
- [[Haunted Objects|Haunting]] tiers and the Daylight Timer.
- Reconnection and host migration. **If the host drops, the match ends.**
- Catch-up regen is implemented but **off** by default, as the scope proposal asks.

### Steam

Built; see **Playing with Steam friends** in the prototype README. Still to do: a real
match between two accounts, and a real app id in place of Valve's test one (480).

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
4. **Play through Steam** with somebody on their own account and computer.
5. Reconnection / host migration, before anyone plays a long match.

Related: [[Technical Design]], [[Development Roadmap]], [[Prototype Scope Proposal]]
