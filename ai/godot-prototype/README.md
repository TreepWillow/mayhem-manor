# Mayhem Manor — loop prototype

A standalone Godot 4 project that plays the **body ↔ ghost rotation**, and nothing else.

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
godot --headless --path ai/godot-prototype scenes/selftest.tscn
```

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

`Esc` quits, `R` restarts after a win.

P2 aims in whatever direction they last moved, since a keyboard player without a
mouse has no spare axis. It is a compromise, and it is noticeable.

---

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
| 4 object types, 6 instances + 2 doors | One per design verb, below |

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

**No sound**, no art, no menu. Every visual is `_draw()` calls, deliberately, so
there are no assets to manage while the numbers are still moving.

---

## Where the numbers live

All of them are in [`scripts/tuning.gd`](scripts/tuning.gd), in one file, marked
either `GDD` (specified in the design notes) or `GUESS` (invented to make it run).
The GUESS values are the ones to argue with — they were picked to be playable, not
because anything says they are right.

A few worth poking first:

- `BODY_PASSIVE_DRAIN` (2.0/sec) — sets possession length more than anything else
- `DODGE_CD_MISSED` (5.0s) — the design says 5; `Balance Concerns` argues for ~2
- `CLOCK_SLOW_FACTOR` (0.45) — how brutal the time aura feels
- `CATCHUP_ENABLED` (false) — flip it once you have enough players to see lockout

---

## Layout

```
scripts/
  tuning.gd          every tunable number, GDD vs GUESS
  world.gd           hub: builds the room, owns players, runs succession
  player.gd          one identity across Ghost / Body / Possessing
  player_input.gd    per-device input with edge detection
  host_body.gd       the single contested body; dodge and damage intake
  possessable.gd     base class for furniture
  obj_box.gd  obj_bookshelf.gd  obj_door.gd  obj_clock.gd
  book.gd            thrown projectile
  breakable_proxy.gd forwards body collisions to breakable furniture
  hud.gd             sanity, damage race, per-player strip, event log
  selftest.gd        headless assertions against the design rules
scenes/
  main.tscn          the game
  selftest.tscn      the test
```
