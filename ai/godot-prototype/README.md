# Mayhem Manor — loop prototype

A standalone Godot 4 project that plays the **body ↔ ghost rotation**, and nothing else.

3D, viewed from a fixed top-down camera.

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

`.godot/` is gitignored, so on a fresh checkout the global class cache does not
exist yet and `--headless` will not build one by itself — every `class_name` comes
back "not declared" and the test hangs instead of failing. The `--import` pass
above fixes it; opening the project in the editor once does the same thing.

It stands up a real 4-player match and asserts the design rules directly —
succession order, the Sanity refund on ejection, carry-in, contact-range
possession, dodge cooldown asymmetry, the Clock's time scaling. 46 checks.
Run it after changing anything in `scripts/`.

---

## Controls

Two keyboard players always exist. A third and fourth are added automatically if
gamepads are connected (up to 4 total).

| | P1 | P2 | Gamepad |
| --- | --- | --- | --- |
| Move | `WASD` | Arrows | Left stick |
| Aim | Mouse | facing direction | Right stick |
| Dodge *(body)* / Possess *(ghost)* | `Space` | `M` | `A` |
| Primary ability | Left click | `.` | `X` |
| Secondary ability | Right click | `,` | `Y` |
| Run *(leaves dust)* | `Shift` | `/` | Right trigger |

Mouse aim raycasts through the camera onto the floor plane rather than reading a
cursor position, so it stays correct if you tilt the camera (see below).

`Esc` (or **Start** on any pad) pauses. `R` restarts after a win.

P2 aims in whatever direction they last moved, since a keyboard player without a
mouse has no spare axis. It is a compromise, and it is noticeable.

---

## The view

The simulation is strictly 2.5D: everything moves on the **XZ plane** with Y up, and
every logic node keeps its origin **on the floor** at `y = 0`. Only meshes are lifted.
A distance check is therefore the same flat floor measurement it was when this
prototype was 2D, and the design rules port over without reinterpretation.

Screen mapping is deliberately unchanged from that 2D build — `+X` is right, `+Z` is
down the screen — so WASD and the mouse read exactly as before.

Three knobs in `scripts/tuning.gd`:

- `CAM_HEIGHT` (16 m) — how much of the manor is in frame
- `CAM_TILT_DEG` (0) — pivots the camera back around the room centre. Straight down
  is the default because that is what "top-down" means here; a few degrees of tilt
  shows object sides if you want more of the 3D read. Aim and movement stay correct
  at any tilt.
- `CAM_FOV` (75) — perspective, not orthographic, on purpose: the slight lean on
  objects near the screen edge is what tells you they have height.

The one directional light is not decoration. The shadow it drops beside each object
is most of what makes a top-down view read as solid rather than as flat shapes.

## Menus

The prototype boots into `scenes/menu.tscn`: **Play**, **Settings**, **Quit**.
In a match, `Esc` or Start opens the pause menu — Resume, Settings, Restart match,
Quit to menu, Quit to desktop — which pauses the tree, so the whole simulation and
the HUD's fading log stop dead rather than running on behind the overlay.

### Settings are the balance knobs, not graphics options

This is a loop prototype, so the settings screen exposes the numbers a playtest
argues about. They apply immediately, including mid-match, and persist to
`user://settings.cfg`:

| | default | why it is in here |
| --- | --- | --- |
| Body sanity drain | 2.0/sec | sets possession length more than anything else |
| Ghost regen | 1.0/sec | GDD value; how fast a ghost can try again |
| Missed-dodge cooldown | 5.0s | GDD says 5, `Balance Concerns` argues ~2 |
| Clock aura slow factor | 0.45x | how brutal the time aura feels |
| Body time to win | 60s | shorter matches show more exchanges per session |
| Catch-up regen | off | the deferred GDD rule, one toggle away |
| Camera tilt / height | 0°, 16 m | framing; the camera re-aims live as you drag |
| Fullscreen | off | shared screen, so bigger is better |

Each row says what the knob does to the match and whether the number is GDD or
GUESS, and once you move one it shows what it was. **Reset to defaults** reads the
values compiled into `tuning.gd` rather than a second copy of them, so it cannot
drift from the design notes.

Those eight values are `static var` in `tuning.gd`; everything else stays `const`.
The headless self-test sets `Settings.ignore_saved` before it builds a World, so it
always asserts against the design defaults and never against whatever you last left
in the menu.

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
| 4 object types, 23 instances | One per design verb, below; placed per **The manor** |

## The manor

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

Each was chosen to test a different verb rather than to fill a catalog.

- **Box** — lunge toward the cursor. Tests telegraph reading: it visibly winds up
  and pulls back before committing, because the design's stated goal is
  *prediction rather than unavoidable damage*.
- **Bookshelf** — throws books from a finite magazine; secondary topples it into a
  breakable blocker. Tests sustained chip damage and a consumable that permanently
  disarms part of the manor.
- **Door** — open/close and lock. Tests route denial with no damage attached. A
  closed unlocked door opens when the body shoves it; a locked one takes three.
- **Clock** — an aura that slows **everything** inside it, including other ghosts'
  projectiles. This is the deliberate technical risk: region-based time scaling
  constrains how projectiles can be built, and it was cheaper to find that out now.

---

## Deliberately not built

Per the scope proposal, not oversights:

- **Body and Ghost roles.** Roles are balance knobs on a loop that has to be fun
  first. Tuning the Little Girl's stealth uptime is meaningless before you know how
  long an average possession lasts.
- **Memory fragments and the escape.** Replaced by the body-time score.
- **Catch-up regen.** Implemented but **off** (`Tuning.CATCHUP_ENABLED`). It fixes a
  lockout problem you cannot observe at 2–4 players; ship flat 1/sec, watch for
  lockout, then switch it on.
- **Haunting**, the other 14 objects, all game modes, lobby settings, networking.

---

## Known limitations

**Shared screen destroys the information asymmetry.** This is the big one. The whole
design rests on ghosts seeing everything while the body infers from dust and object
tells — and on one monitor, the body's player can see every ghost. The prototype can
tell you whether the *rotation and economy* feel good. It cannot tell you whether the
hunt feels good. That needs the networked build.

**Ghost aim for P2** is movement facing, not a real aim axis.

**No sound**, no art, no menu. Every visual is a primitive mesh built in code —
boxes, spheres, cylinders and `Label3D` tags, all from `scripts/vis.gd` — deliberately,
so there are still no assets to manage while the numbers are moving.

---

## Where the numbers live

All of them are in [`scripts/tuning.gd`](scripts/tuning.gd), in one file, marked
either `GDD` (specified in the design notes) or `GUESS` (invented to make it run).
The GUESS values are the ones to argue with — they were picked to be playable, not
because anything says they are right.

Eight of them can also be moved from the in-game Settings menu; see **Menus** above.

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
  settings.gd        the knob table, defaults capture, load/save
  settings_panel.gd  the Settings screen, shared by both menus
  main_menu.gd       Play / Settings / Quit; loads settings on boot
  pause_menu.gd      Esc or Start; pauses the tree
  ui.gd              menu widget factories: panel, button, slider, note
  vis.gd             primitive-mesh factories: box, sphere, ring, disc, Label3D
  world.gd           hub: the floor plan, lights, camera, runs succession
  player.gd          one identity across Ghost / Body / Possessing  (Node3D)
  player_input.gd    per-device input; mouse aim raycasts onto the floor plane
  host_body.gd       the single contested body       (CharacterBody3D, floating)
  possessable.gd     base class for furniture        (Node3D + halo + Label3D)
  obj_box.gd  obj_bookshelf.gd  obj_door.gd  obj_clock.gd
  book.gd            thrown projectile               (Area3D)
  breakable_proxy.gd forwards body collisions to breakable furniture
  hud.gd             sanity, damage race, per-player strip, event log (CanvasLayer)
  selftest.gd        headless assertions against the design rules
scenes/
  menu.tscn          the main menu -- the boot scene
  main.tscn          the game
  selftest.tscn      the test
```

The HUD is the one thing the move to 3D did not touch: it was already a `CanvasLayer`
drawing in screen space, and it still is.
