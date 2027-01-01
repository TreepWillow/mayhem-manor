# Mayhem Manor — loop prototype

A standalone Godot 4 project that plays the **body ↔ ghost rotation**, and nothing else.

3D, in third person, first person or from above. Play it alone against bots, online, or sharing a screen.

Built to the cut in [`ai/notes/Prototype Scope Proposal.md`](../notes/Prototype%20Scope%20Proposal.md),
which names the one question a first playable should answer:

> Is the body ↔ ghost rotation fun when the Sanity economy actually cycles?

Everything here exists to answer that. Everything that does not serve it was left out
on purpose — see **Deliberately not built** below.

---

## Running it

Requires Godot 4.6+ (developed and tested against 4.7.2).

```bash
godot --path ai/godot-prototype            # or: open the folder in the Godot editor
```

Run the rules self-test:

```bash
godot --headless --path ai/godot-prototype --import          # first run only
godot --headless --path ai/godot-prototype scenes/selftest.tscn
```

What each side is allowed to see and hear, in a solo match:

```bash
godot --headless --path ai/godot-prototype scenes/viewtest.tscn
```

And the networking smoke test, which needs two processes — host first:

```bash
NET_ROLE=host   godot --headless --path ai/godot-prototype scenes/nettest.tscn &
NET_ROLE=client godot --headless --path ai/godot-prototype scenes/nettest.tscn
```

It stands up a real two-peer match over ENet and asserts from both sides — that the
lobby replicates, that a client's input drives its player on the host, and above all
what the body's client is *not* told.

`.godot/` is gitignored, so on a fresh checkout the global class cache does not
exist yet and `--headless` will not build one by itself — every `class_name` comes
back "not declared" and the test hangs instead of failing. The `--import` pass
above fixes it; opening the project in the editor once does the same thing.

It stands up a real 4-player match and asserts the design rules directly —
succession order, the Sanity refund on ejection, carry-in, contact-range
possession, dodge cooldown asymmetry, the Clock's time scaling, remapping keys. 73 checks.
Run it after changing anything in `scripts/`.

Every floor plan, and what every possessable does (122 checks):

```bash
godot --headless --path ai/godot-prototype scenes/maptest.tscn
```

How a match starts: the look round, the tutorial played right through, and that every
button's description fits (40 checks): `--fixed-fps 60 scenes/starttest.tscn`. Run with
`NET_ROLE=host` and `NET_ROLE=client` it checks that everybody online has to be ready.

What each Ghost Role can do (44 checks): `scenes/powertest.tscn`. Stairs, floating
through ceilings, and nothing reaching from one storey to another (19 checks):
`--fixed-fps 60 scenes/floortest.tscn`.

Two more need two processes, like the networking test. `scenes/looptest.tscn` goes
lobby, match, another match, lobby again, with NPC ghosts. `scenes/feeltest.tscn`
measures how a guest's screen feels over a pretend internet line:

```bash
NET_LAG=40,15,2 NET_ROLE=host   godot --headless --path ai/godot-prototype scenes/feeltest.tscn &
NET_LAG=40,15,2 NET_ROLE=client godot --headless --path ai/godot-prototype scenes/feeltest.tscn
```

That is 40 ms each way, up to 15 more at random, 2 in 100 lost. `FEEL_SOAK=45` on both
plays a full house for that long instead and looks for jolts and dropped frames
(`FEEL_MAP=great` for the big one), and `FEEL_STAIRS=1` watches a guest change floors.
`NET_PORT` lets several run at once.

---

## Controls

**Alone or online** you have the whole keyboard and mouse, or a gamepad: the mouse
or right stick turns the camera, and movement and aim follow it. `V` (or clicking the
right stick) goes round three views: third person, first person and bird's eye, which
looks down on your floor with the roof off, aims with the cursor and zooms with the
mouse wheel. `H` toggles the hint line.

**New here?** The main menu has a **Tutorial**: eleven short steps in a real house, from
drifting about to taking the body and dodging.

**Before each match** there are 45 seconds to look round. Everybody can move, climb into
furniture and change floors, but nothing hurts or scores. `Enter` (Back on a gamepad)
starts sooner; online, once everybody has pressed it. The length is in Settings.

**Sharing a screen**, two keyboard players always exist, and a third and fourth are
added if gamepads are connected.

| | P1 (and solo/online) | P2 | Gamepad |
| --- | --- | --- | --- |
| Move | `WASD` | Arrows | Left stick |
| Aim | Mouse | facing direction | Right stick |
| Dodge *(body)* / Possess *(ghost)* | `Space` | `M` | `A` |
| First ability | Left click | `.` | `X` or right trigger |
| Second ability | Right click | `,` | `Y` or left trigger |
| Rush *(leaves dust)* | `Shift` | `/` | Left stick click or right bumper |
| Up / down a floor *(ghost, Great House)* | `E` / `Q` | | D-pad up / down |

These are the defaults. **Settings > Controls** changes any of them, with a spare for
each, and the hints on screen always show what is really bound (`scripts/binds.gd`).

Drift into the glass of a mirror to come out of its partner, as the body or as a ghost.

Aim is where the reticle meets the floor, raycast through the camera, so it is
correct in either view.

`Esc` (or **Start** on any pad) pauses. After a win there are buttons to play again; online
the host can also take everybody back to the lobby.

P2 aims in whatever direction they last moved, since a keyboard player without a
mouse has no spare axis. It is a compromise, and it is noticeable.

---

## The view

The simulation is strictly 2.5D: everything moves on the **XZ plane** with Y up, and
every logic node keeps its origin **on the floor** at `y = 0`. Only meshes are lifted.
A distance check is therefore the same flat floor measurement it was when this
prototype was 2D, and the design rules port over without reinterpretation.

**Third person** whenever the screen belongs to one player (solo, online). The camera
sits behind your ghost, your body, or the furniture you are in. As the body it stops at
walls; as a ghost it passes through them, the outside ones included, and cuts away
whatever is in between.

**First person**, if you prefer it: `V` during a match, or **First-person view** in
Settings, and it is remembered. It is a choice about one screen only, so online each
player picks their own and nobody else can tell. As the body you see your own hand and
lantern, which points where you look; as a ghost you see from its eyes; in furniture you
look out of the eyes painted on it, from the floor for a Rug and from above for a
Bookshelf. Your own model is left out of your view but still casts a shadow. Walls stay
solid to look at, so a ghost relies on the glow and the marker instead of the cutaway.
Climbing into something while facing the wall behind it turns you round, and stepping
out of a mirror or painting leaves you facing the room.

**Seeing through walls.** Anyone a player is entitled to see anywhere in the house
glows through walls in their colour: for a ghost, that is the body and every other
ghost, including the furniture they are in. The body gets no such glow, because by
design it cannot see ghosts at all. It has dust, creaks, glowing eyes and rattling.

**Overhead** when the screen is shared, since there is nobody to stand behind.

Everything is modelled in code and drawn with one stylised shader; there are no imported
models or textures.

## Bots

**Play against bots**: 1–7 opponents, three tempers (Timid, Restless, Vengeful), either
mode, and your own two roles. A bot is a `PlayerInput`, so it is bound by every cooldown
and rule you are, and by the information rules: as the body it knows only that something
nearby is haunted, never by whom.

To measure instead of play:

```bash
SIM_MATCHES=4 SIM_BOTS=4 SIM_SKILL=1 SIM_MODE=koth SIM_MAP=cellars \
  godot --headless --fixed-fps 60 --path ai/godot-prototype scenes/botsim.tscn
```

`python3 tools/balance.py` plays dozens at once and compares every role, piece of
furniture and number of players.

It reports match and possession length, hits, where ghosts spent their time, and whether
any match got stuck.

## Sound

`node tools/make_audio.mjs` synthesises everything in `audio/` (needs node and ffmpeg).
Nothing is sampled. The match theme has a second, urgent layer that fades in as the
current possession nears its end or somebody nears a win. The body hears furniture creak
when a ghost climbs in, but never the ghost.

## Menus

The prototype boots into `scenes/menu.tscn`: **Play against bots**, **Share this
screen**, **Play online**, **Settings**, **Quit**, over a live match between bots.
In a match, `Esc` or Start opens the pause menu — Resume, Settings, Restart match,
Quit to menu, Quit to desktop — which pauses the tree, so the whole simulation and
the HUD's fading log stop dead rather than running on behind the overlay.

### Settings

The two speeds come first, then first-person view and comfort: music and effects volume, look sensitivity, camera
distance, and lamp shadows (turn those off first if the game runs slowly). The rest
are the balance numbers a playtest argues about. All apply immediately, including mid-match, and persist to
`user://settings.cfg`:

| | default | why it is in here |
| --- | --- | --- |
| Movement speed | 0.75x | walking, running and rolling for everyone; attacks keep their speed |
| Game speed | 1.0x | the whole match at once; online, the host's counts for everyone |
| First-person view | off | your screen only; `V` switches it mid-match |
| Body sanity drain | 2.0/sec | sets possession length more than anything else |
| Ghost regen | 1.0/sec | GDD value; how fast a ghost can try again |
| Missed-dodge cooldown | 5.0s | GDD says 5, `Balance Concerns` argues ~2 |
| Clock aura slow factor | 0.45x | how brutal the time aura feels |
| Body time to win | 60s | shorter matches show more exchanges per session |
| Catch-up regen | off | the deferred GDD rule, one toggle away |
| Shared-screen camera tilt / height | 24°, 31 m | framing; re-aims live as you drag |
| Fullscreen | off | shared screen, so bigger is better |

Each row says what the knob does to the match and whether the number is GDD or
GUESS, and once you move one it shows what it was. **Reset to defaults** reads the
values compiled into `tuning.gd` rather than a second copy of them, so it cannot
drift from the design notes.

The balance values are `static var` in `tuning.gd`; everything else stays `const`.
The headless self-test sets `Settings.ignore_saved` before it builds a World, so it
always asserts against the design defaults and never against whatever you last left
in the menu.

## Online

**Main menu → Play online → Host a lobby**, and tell the others the address the
lobby shows. They pick **Join** and type it in. Up to 8 players, one per machine.

### How it is wired

The host is authoritative and also plays. Clients simulate nothing: they send input
up and draw the snapshots that come back at 20 Hz.

That is not an arbitrary choice. `ai/notes/Vision and Information.md` requires the
body to see no ghosts, and `ai/notes/Technical Design.md` names the failure mode:
the server "must not send ghost positions to the body's client at all (or they can be
datamined)". So the filtering happens when the packet is built, not when the frame is
drawn:

| | sent to a ghost's client | sent to the body's client |
| --- | --- | --- |
| Ghost positions | yes | **no** |
| Who is inside a haunted object | yes | **no** — only *that* something is |
| The body's memory fragments | yes | its own, naturally |
| Dust from running ghosts | yes | yes — one of the body's few reads |
| Sanity, damage race, standings | yes | yes — the HUD needs them by design |

Clients are not trusted with secrets they are supposed to be hunting for, so there is
nothing in a client's memory to datamine. A player's memory fragments
go to that player, and to the ghosts while that player holds the body, so they can
get ahead of it.

### The lobby

Per `ai/notes/Lobby and Match Settings.md`:

- **Both roles, locked for the match.** Everyone picks a Body Role and a Ghost Role.
  They persist across every possession and duplicates are allowed. Everyone can see
  everyone's pair, which is the point — you are committing to one hunting style and
  one survival style where opponents can plan against both.
- **Who starts with the body**, or Random.
- **Game mode** and, for Fragments, how many each. The slider stops at the chosen
  house's room count, because fragments are placed one per room; the note asks for that
  ceiling to be surfaced rather than silently clamped, so the lobby says it out loud.

### Game modes

- **King of the Hill** — hold the body for a cumulative 60 seconds. This is what the
  prototype has always scored. Note it is the *Timed*/"longest time with body"
  scoring from `Game Mode Catalog.md`, not that catalog's King Of The Hill, which
  additionally requires surviving **without being hit** and lays a damaging trail
  behind the body. That variant is not built.
- **Memory Fragments** — the catalog's *Classic*. Each player gets their own set,
  placed one per room, visible only to them, collectable only while holding the body,
  and permanent: ejection takes nothing back. Collect the set and the front door
  ends the match on touch.

### Roles

Four ghost roles and five body roles, from the catalogs. The notes say what each role
is *for* but give no numbers, so every modifier is a **GUESS** and deliberately small
— a role should colour how you play, and nothing is tuned enough yet for one to
decide a match. Two carry known holes from the catalogs and are marked `(!)` in the
lobby: the **Banshee** is written as a placeholder, and the **Paranormal
Investigator** has no miss penalty defined.

### Playing with Steam friends

**Play online → Host for Steam friends** opens a friends-only lobby. Friends join from
their own **Play online** screen, where whoever is hosting is listed, or by accepting an
invite sent from the lobby. Steam carries the traffic, so there is no address to type and
no port to open. Everyone needs Steam running, their own account, and to be friends with
the host. Hosting and joining by address is still there underneath, without Steam.

- `scripts/steam_link.gd` is all of it. It opens and joins Steam lobbies and hands `Net`
  a `SteamMultiplayerPeer`; past that point nothing can tell it from ENet.
- The addon is **GodotSteam GDExtension 4.24** (MIT) in `addons/godotsteam`, cut down to
  64-bit Windows and Linux. Its editor plugin, a self-updater, is left out. Without the
  addon, or without Steam, the rest of the game works as before.
- `APP_ID` is **480**, Valve's public test app, so Steam calls the game "Spacewar". Put
  the real id there once the game has one. Lobbies are labelled so that nobody else's
  Spacewar lobbies show up, and carry `Net.VERSION`: raise it when a change to the
  network messages means old copies cannot play with new ones.
- Steam is started only when somebody opens **Play online**, not for a match against bots.
- `scenes/steamtest.tscn` runs it against a stand-in for Steam. The real thing needs two
  accounts on two computers.

### Making a build to send

```bash
godot --headless --path ai/godot-prototype --export-release Windows
godot --headless --path ai/godot-prototype --export-release Linux
```

They land in `build/`, which git ignores. Send the whole folder zipped: the `.dll` or
`.so` files beside the game are what let it talk to Steam. This needs Godot's export
templates for the same version of Godot.

## What a match is

You start as a ghost. One player is given the body at random — after that it is
only ever **won**.

- The body drains Sanity constantly and collects nothing but time.
- Ghosts regenerate 1 Sanity/sec, travel to furniture, and attack the body.
- When the body hits 0, **the ghost who dealt the most damage takes it** (ties go
  to the nearest ghost). The ejected player is refunded to 100 and thrown clear.
- The incoming player **carries their own Sanity in** — spend it hunting and you
  inherit a short turn.

**Win:** hold the body for a cumulative 60 seconds.

That last part is a deliberate stand-in. Memory fragments and the escape are not
built; body time is the scoring resource they represent, so the prototype scores it
directly.

---

## What is implemented

| System | Notes |
| --- | --- |
| One shared Sanity bar per player | 0–100, same value in every state |
| Body drain / ghost regen / reset to 100 on ejection | The full economy cycle |
| Carry-in | You enter the body on whatever you had left |
| Succession by most damage, nearest ghost on a tie | The competitive core |
| **Damage race HUD** | Leader + two runners-up, live |
| Ejection launch | Thrown away from the incoming body |
| Dodge | 0.5s i-frames; 1s cooldown on a block, 5s on a miss; directional = roll |
| Possession | Contact range, first-come, one object per ghost, no displacement |
| Dust particles | Emitted when running, not walking |
| 4 maps | The Old Manor, the Nursery Wing, the Cellars, the Great House |
| 16 object types | 36 to 48 of them per map, 214 in the Great House; see **The objects** |

## The maps

Pick one under **House** in the bot match card or the online lobby. A shared-screen
match uses whichever was last picked for bots.

| | Areas | What it is like |
| --- | --- | --- |
| **The Old Manor** | 10 | One long gallery with the whole house hanging off it |
| **The Nursery Wing** | 11 | Two long passages with rooms strung between them, and seven dolls |
| **The Cellars** | 13 | A ring of stone tunnels round a wine vault, and eight barrels |
| **The Great House** | 40 | Four floors joined by six staircases. Ghosts go through the ceilings; not for a shared screen |

They are data, in [`scripts/maps.gd`](scripts/maps.gd): rooms, walls with doorway gaps,
solid furniture, possessables, doors, starting spots and the front door. To add one, add
an entry there and its name to `ORDER`, give each room a look in `Manor.THEME`, and run
`scenes/maptest.tscn`, which finds sealed rooms, empty rooms, blocked doorways, things
stuck in walls and unpaired mirrors. Windows, pictures, lamps and rugs are placed
automatically unless the plan says otherwise.

## The Old Manor

A floor plan, not an arena. The layout rule falls out of what the objects can do:
a trap only threatens the body if the body has to walk past it, so the manor is
built to deny open ground.

```
    0         430      900    1180        1576
    +---------+--------+------+-----------+  24
    | LIBRARY | DINING | STUDY|CONSERVATRY|
    |   []    |  []    |  []  |    []     |     [] = doorway
    +---[]----+--[]----+-[]---+----[]-----+  360
    |              THE GALLERY            |
    +--[]--+-[]-+-[]--[]-+--[]--+---[]----+  500
    |KITCHEN|SCU| ENTRANCE |DRAWING|BILLIARD|
    |       |LLY|   HALL   |       |        |
    +-------+---+----------+-------+-------+  876
          400  560       1030    1330
```

- **Corridors are lined, not empty.** The Gallery is the quickest way across the
  house, and every stretch of it is covered — a long-case clock whose aura reaches
  both the Dining and Hall doorways, crates narrowing it either side, and a
  bookshelf at the east end firing the full length of it.
- **Rooms have their middles taken up.** The dining table, the billiard table, the
  kitchen island, the staircase. Crossing a room means hugging a wall, and the
  walls are where the furniture stands. The Dining Room is the clearest case: the
  table is 8 m long, so the Gallery door turns you into one of two narrow lanes
  and there is something waiting in both.
- **A room is only left open where a real manor would leave it open.** The Drawing
  Room seats people round the edges; the Conservatory keeps its planting in the
  middle. Neither is a rest stop, because both are through-routes.
- **Every room has at least two ways out**, most of them an enfilade door into the
  next room, so a chase has somewhere to go and the Door objects have a route
  worth denying.

Static furniture is not possessable — it exists to decide where the body may
walk, which is what puts it inside reach of the things that are. Its **height is
load-bearing**: books fly at `PROJECTILE_Y`, so a dining table stops them and
becomes cover, while a low sofa blocks the body and lets them pass over.

Bookshelves and clocks are solid too, since furniture the body could walk through
would not narrow the room it is lining. The Box deliberately is not: it attacks by
moving its own transform, and a static body teleporting into the host body would
shove it somewhere unpredictable.

Two of the self-test's checks guard the plan rather than the rules: that no room
is left without something possessable in it, and that a body-sized probe can reach
every room **with all four doors shut** — which catches a room walled off by
accident, or a squeeze the body cannot actually fit through.

### The objects

Everything in `ai/notes/Object Catalog.md`. Cooldowns, durations and use counts are the
designer's; **damage, speed and range are not written down anywhere, so all of those are
GUESS** in `tuning.gd`.

The first four were chosen to test a different verb each:

- **Box** — lunge toward the cursor. Tests telegraph reading: it visibly winds up
  and pulls back before committing, because the design's stated goal is
  *prediction rather than unavoidable damage*.
- **Bookshelf** — throws books from a finite magazine; secondary topples it into a
  breakable blocker. Tests sustained chip damage and a consumable that disarms
  part of the manor for a while.
- **Door** — open/close and lock. Tests route denial with no damage attached. A
  closed unlocked door opens when the body shoves it; a locked one takes three.
- **Clock** — an aura that slows **everything** inside it, including other ghosts'
  projectiles. This is the deliberate technical risk: region-based time scaling
  constrains how projectiles can be built, and it was cheaper to find that out now.

The rest of the catalog:

| | Left click | Right click |
| --- | --- | --- |
| **Doll** | Walk for 3 s | Knife slash |
| **Chair** | Lunge: quicker, shorter and softer than the Trunk | |
| **Barrel** | Roll until it hits a wall or the body, and stay there | |
| **Rug** | Unroll, or roll back up; both hit | |
| **Dresser** | Throw a shirt | Topple, once |
| **Dishes** | Float for 2 s, then a volley. Two volleys and it is gone | |
| **Window** | A cone of glass. One use | |
| **Candle** | Walk for 5 s, then melt | Breathe fire, then melt |
| **Painting** | Walk for 3 s; left standing it blocks the way until broken | A 3 s portal out of another painting |
| **Lamp** | The body can barely see for 3 s | |
| **Piano** | A ring that runs outward and can be rolled through | |
| **Mirror** | Nothing to press: it sends the body to the wrong mirror while you are in it | |

**Mirrors** are the body's fast travel: walk into one and come out of its partner of the
same colour. Both sides see the pairs on the corner map. Haunted glass turns a sickly
green, which only somebody looking at it will notice.

---

## Deliberately not built

Per the scope proposal, not oversights:

- **Role abilities.** Roles exist as small modifiers and as costumes; the Shriek,
  the Lullaby and the rest of the catalogs do not.
- **Memory fragments and the escape.** Built after all, because the lobby offers
  the mode -- but only the Classic rules: one set each, one per room, owner-only,
  permanent, front door on touch. There are no hidden-fragment or team variants.
- **Catch-up regen.** Implemented but **off** (`Tuning.CATCHUP_ENABLED`). It fixes a
  lockout problem you cannot observe at 2–4 players; ship flat 1/sec, watch for
  lockout, then switch it on.
- **Haunting** and the other four game modes.

---

## Known limitations

**Shared screen destroys the information asymmetry — so play solo or online instead.** The
whole design rests on ghosts seeing everything while the body infers from dust and
object tells, and on one monitor the body's player can see every ghost. Local play
can still only tell you whether the *rotation and economy* feel good. Against bots or
online the asymmetry is real: the host never sends ghost positions to whoever is holding
the body. See **Online**, below.

**Steam play has not met two real accounts yet.** It is tested against a stand-in.

**Ghost aim for P2** is movement facing, not a real aim axis.

**Bots are opponents, not a balance oracle.** They follow the rules, but nobody has
yet compared how they play with how people do.

**The sound has been measured, not listened to.** Tuning, loudness, clipping and loop
seams were checked by program; whether it is any good needs ears.

---

## Where the numbers live

All of them are in [`scripts/tuning.gd`](scripts/tuning.gd), in one file, marked
either `GDD` (specified in the design notes) or `GUESS` (invented to make it run).
The GUESS values are the ones to argue with — they were picked to be playable, not
because anything says they are right.

Several of them can also be moved from the in-game Settings menu; see **Menus** above.

**Units.** The first pass of this prototype was 2D and its numbers were pixels on a
1600×900 room. Those numbers had been played, so they are kept verbatim and
multiplied by `S` (0.025) to land in metres — the manor floor is 40 × 22.5 m. Do not
fold the arithmetic away: the left-hand number is the one the design notes and the
playtests talk about.

A few worth poking first:

- `BODY_PASSIVE_DRAIN` (2.0/sec) — sets possession length more than anything else
- `DODGE_CD_MISSED` (5.0s) — the design says 5; `Balance Concerns` argues for ~2
- `CLOCK_SLOW_FACTOR` (0.45) — how brutal the time aura feels
- `CATCHUP_ENABLED` (false) — flip it once you have enough players to see lockout

---

## Layout

```
scripts/
  tuning.gd          every tunable number, GDD vs GUESS, plus the unit scale
  net.gd             autoload: transport, lobby state, snapshots
  roles.gd           the Body and Ghost role catalogs and their modifiers
  lobby_menu.gd      the lobby: roles, first body, mode, readiness
  settings.gd        the knob table, defaults capture, load/save
  settings_panel.gd  the Settings screen, shared by both menus
  main_menu.gd       Play / Settings / Quit; loads settings on boot
  tutorial.gd        the guided match
  pause_menu.gd      Esc or Start; pauses the tree
  ui.gd              menu widget factories: panel, button, slider, note
  vis.gd             rings, markers and labels
  match_config.gd    what kind of match to start: solo, shared, watching; bots, mode
  bot_input.gd       an NPC player: a PlayerInput that presses the same buttons
  nav.gd             the walking grids the body bot plans on, and the way by the stairs
  floor_plan.gd      one storey: its rooms, walls and stair holes
  stairs.gd          a flight between two storeys
  sculpt.gd          modelling in code: lathes, boxes, balls, with a material kind
  manor.gd           the house: walls, floors, windows, lamps, furniture
  body_model.gd  ghost_model.gd    the characters, one outfit per role
  camera_rig.gd      third and first person, the shared overhead view, the menu's drift
  view_hand.gd       your hand and lantern, in first person
  fx.gd  sfx.gd      bursts, rings, the through-wall glow; every sound (autoload)
  world.gd           hub: the floor plan, rules, snapshots, runs succession
  player.gd          one identity across Ghost / Body / Possessing  (Node3D)
  player_input.gd    per-device input; mouse aim raycasts onto the floor plane
  host_body.gd       the single contested body       (CharacterBody3D, floating)
  possessable.gd     base class for furniture        (Node3D + halo + Label3D)
  obj_box.gd  obj_bookshelf.gd  obj_door.gd  obj_clock.gd
  book.gd            thrown projectile               (Area3D)
  breakable_proxy.gd forwards body collisions to breakable furniture
  steam_link.gd      autoload: Steam lobbies, invites and the Steam connection
  hud.gd             sanity, damage race, per-player strip, event log (CanvasLayer)
  selftest.gd  viewtest.gd  nettest.gd    headless assertions
  botsim.gd          bots against bots, faster than real time, with statistics
  shot.gd            screenshots from any camera, for looking at the thing
shaders/             one for props, plus floors, ghosts, glow, flame, windows
audio/               generated by tools/make_audio.mjs; do not edit by hand
fonts/               Noto Serif Display, SIL Open Font License 1.1
scenes/
  menu.tscn          the main menu -- the boot scene
  lobby.tscn         the online lobby
  main.tscn          the game
  selftest.tscn      the rules test
  steamtest.tscn     hosting and joining through Steam, against a stand-in
  viewtest.tscn      who may see and hear what
  botsim.tscn        bots against bots
  nettest.tscn       the two-process networking test
```
