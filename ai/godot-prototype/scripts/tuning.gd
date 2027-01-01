class_name Tuning
extends RefCounted

## Every tunable number in the prototype, in one place.
##
## The whole point of this build is to find out how these feel, so they are
## constants in one file rather than scattered through the entity scripts.
## Values marked GDD come straight from the design notes; values marked GUESS
## had no number written anywhere and were invented to make the thing run.
##
## UNITS. The prototype is 3D with a top-down camera. The simulation lives on
## the XZ plane with Y up, and every logic node keeps its origin ON the floor
## (y = 0) -- only child meshes are lifted. That way a distance check is the
## same flat measurement the 2D build made, and the design rules port verbatim.
##
## The first pass of this prototype was 2D and its numbers were in pixels on a
## 1600x900 room. Those numbers were playtested, so they are kept here verbatim
## and multiplied by S to land in metres. Do not "simplify" the arithmetic away:
## the left-hand number is the one the design notes and the playtests talk about.

## Design pixels -> metres. 1600x900 px becomes a 40 x 22.5 m manor floor.
const S := 0.025

## A few values are `static var` rather than `const`: those are the ones the
## in-game Settings menu can move while the prototype is running, because they
## are the ones a playtest actually argues about. Everything else is `const`,
## including S and anything derived from it -- the room is built once.
##
## Reading them is unchanged (`Tuning.BODY_PASSIVE_DRAIN`), and the compiled
## value here is still the default: scripts/settings.gd captures these before it
## applies anything saved, so "Reset to defaults" always comes back to this file.

# --- Sanity economy (GDD: ai/notes/Sanity System.md) -------------------------
const SANITY_MAX := 100.0                 # GDD
const SANITY_START := 100.0               # GDD
static var BODY_PASSIVE_DRAIN := 2.0      # GUESS: per second, "slowly decrease"  [settings]
static var GHOST_REGEN := 1.0             # GDD: 1 sanity per second              [settings]

## Catch-up regen: +1/sec per body exchange sat out, reset on taking the body.
## Prototype Scope Proposal says ship flat first and add this once matches are
## big enough for lockout to be observable. Flip to true to try it.
static var CATCHUP_ENABLED := false       # GDD (deferred)                        [settings]
const CATCHUP_PER_EXCHANGE := 1.0         # GDD

# --- Movement (metres/sec) --------------------------------------------------
## Multiplies every walk, run and roll: the body, the ghosts and furniture on legs.
## Attacks keep their own speed. 1.0 was the first build; the designer found it too fast.
static var MOVE_SPEED := 0.75             # GUESS                                 [settings]
## The whole match, attacks and cooldowns included. Online, the host's counts.
static var GAME_SPEED := 1.0              #                                       [settings]
const BODY_SPEED := 250.0 * S             # GUESS
const GHOST_WALK_SPEED := 275.0 * S       # just faster than the body (designer, 2026-12-31)
const GHOST_WARP_COOLDOWN := 1.6          # GUESS: before a ghost may use another mirror
const GHOST_RUN_SPEED := 475.0 * S        # a real dash: was 330 (designer, 2026-12-31). Leaves dust
const DUST_INTERVAL := 0.055              # GUESS
const DUST_LIFETIME := 0.9                # GUESS
const DUST_SIZE := 0.09                   # GUESS: metres, grows as it fades

# --- Dodge (GDD: ai/notes/Combat and Dodge.md) ------------------------------
const DODGE_IFRAMES := 0.5                # GDD
const DODGE_CD_BLOCKED := 1.0             # GDD
static var DODGE_CD_MISSED := 5.0         # GDD -- Balance Concerns argues ~2.0   [settings]
const ROLL_SPEED := 560.0 * S             # GUESS
const ROLL_TIME := 0.22                   # GUESS

# --- Possession (GDD: ai/notes/Object System.md) ----------------------------
const POSSESS_RANGE := 48.0 * S           # GDD: "close to it or touching"
const EJECT_LAUNCH_DIST := 190.0 * S      # GUESS
const EJECT_LAUNCH_TIME := 0.35           # GUESS

## Three ghosts against the body is what the numbers here are set for. With more,
## each hit hurts a little less, and with fewer a little more, so that a turn as
## the body lasts about as long whoever turns up.
const CROWD := 3.0                        # GUESS
const CROWD_EASE := 0.35                  # GUESS: 0 is no help at all, 1 cancels it out

# --- Ghost Roles (GDD: obsidian-vault/Ghost Roles.md) ------------------------
const SANITY_FLOOR := 5.0                 # GUESS: an ability never takes your last
const TELEPORT_CD := 3.0                  # GDD
const TELEPORT_RANGE := 14.0              # GUESS: metres
const CLONE_CD := 5.0                     # GDD
const CLONE_COST := 10.0                  # GUESS: "costs Sanity"
const CLONE_LIFE := 20.0                  # GUESS
const CLONE_PACE := 0.85                  # GUESS: of a ghost's drift
const CLONE_RUN_SPEED := 280.0 * S        # GUESS: the body can only just be caught by it
const CLONE_SIGHT := 5.0                  # GUESS
const CLONE_REACH := 1.7                  # GUESS
const CLONE_WINDUP := 0.55                # GUESS: it can be seen for this long
const CLONE_DAMAGE := 13.0                # GUESS
const SHADE_NEAR := 4.5                   # GUESS: "near the Body"
const SHADE_DRAIN := 2.0                  # GUESS: per second, and no regen meanwhile

const HAUNT_TIME := 30.0                  # GDD
const HAUNT_CHARGES := 3                  # GDD
const HAUNT_RECHARGE := 10.0              # GDD
const HAUNT_RADIUS := 6.0                 # GUESS: "nearest", "nearby", "near a Poltergeist"
const HAUNT_BITE := 0.85                  # GUESS: hits this hard with nobody inside
const HAUNT_TRIGGER := 6.5                # GUESS: "once the body is near enough"
const HAUNT_NOTICE := 0.35                # GUESS: near for this long before it acts
const MASS_HAUNT_TIME := 5.0              # GDD
const MASS_HAUNT_CD := 10.0               # GDD
const MASS_HAUNT_COST := 25.0             # GUESS

const CHASE_SPEED := 1.6                  # GUESS
const CHASE_TIME := 2.5                   # GUESS
const CHASE_CD := 8.0                     # GUESS: none is written down
const MANIFEST_TIME := 3.0                # GUESS
const MANIFEST_SPEED := 0.6               # GUESS
const MANIFEST_RADIUS := 3.2              # GUESS
const MANIFEST_DAMAGE := 20.0             # GUESS
const MANIFEST_CD := 15.0                 # GDD
const MANIFEST_COST := 20.0               # GUESS
const WRAITH_GRUDGE := 1.5                # GUESS: the next hit after the body blocks one

# --- Win condition ----------------------------------------------------------
## The prototype substitutes "most body time" for fragments + escape, exactly as
## Prototype Scope Proposal suggests. Fragments are deliberately not built.
## Anything used up or broken is back this long after. 0 is never (as first designed).
static var RESPAWN := 30.0                # GUESS (designer, 2026-12-31: not gone for good) [settings]
static var INTERMISSION := 45.0            # GUESS: seconds to look round first        [settings]
static var WIN_BODY_SECONDS := 90.0        #                                       [settings]

## How long the body has to stay beside a memory to recover it. At 0 a match with
## eight of them was over in three quarters of a minute.
static var FRAGMENT_TIME := 2.0           # GUESS                                 [settings]

# --- Box: melee burst, tests telegraph reading ------------------------------
const BOX_WINDUP := 0.35                  # GUESS: the "Attacking" warning state
const BOX_LUNGE_TIME := 0.16              # GUESS
const BOX_RETURN_TIME := 0.5              # GUESS
const BOX_LUNGE_DIST := 200.0 * S         # GUESS
const BOX_DAMAGE := 12.0                  # GUESS
const BOX_CD := 3.0                       # GDD
const BOX_HIT_RADIUS := 34.0 * S          # GUESS

# --- Bookshelf: ranged chip + one-shot blocker ------------------------------
const SHELF_CD := 1.0                     # GDD
const SHELF_WINDUP := 0.18                # GUESS
const SHELF_MAGAZINE := 8                 # GDD says "finite", count is a GUESS
const BOOK_SPEED := 460.0 * S             # GUESS
const BOOK_DAMAGE := 6.0                   # GUESS
const BOOK_LIFETIME := 2.5                # GUESS
const SHELF_FALL_DAMAGE := 14.0           # GUESS
const SHELF_FALL_RADIUS := 78.0 * S       # GUESS
const SHELF_BREAK_HITS := 3               # GUESS

# --- The rest of the catalog -------------------------------------------------
# Cooldowns, durations and use counts are the designer's (ai/notes/Object
# Catalog.md). No damage, speed or range is written down anywhere: all GUESS.
const CHAIR_WINDUP := 0.26                # GUESS: quicker than a Trunk...
const CHAIR_LUNGE_DIST := 165.0 * S       # GUESS: ...shorter...
const CHAIR_DAMAGE := 9.0                 # GUESS: ...and softer

const BARREL_CD := 3.0                    # GDD
const BARREL_WINDUP := 0.45               # GUESS
const BARREL_SPEED := 360.0 * S           # GUESS: faster than the body can run
const BARREL_DAMAGE := 14.0                # GUESS
const BARREL_HIT_RADIUS := 30.0 * S       # GUESS

const RUG_CD := 3.0                       # GDD
const RUG_WINDUP := 0.30                  # GUESS
const RUG_TIME := 0.38                    # GUESS
const RUG_LENGTH := 172.0 * S             # GUESS
const RUG_DAMAGE := 10.0                  # GUESS

const DISHES_USES := 2                    # GDD
const DISHES_FLOAT := 2.0                 # GDD
const DISHES_SPREAD := 34.0               # GUESS: degrees, seven pieces across it
const DISH_DAMAGE := 6.0                   # GUESS: each; two or three connect

const WINDOW_WINDUP := 0.55               # GUESS
const WINDOW_RANGE := 185.0 * S           # GUESS
const WINDOW_ANGLE := 36.0                # GUESS: half the cone, degrees
const WINDOW_DAMAGE := 18.0               # GUESS: one use, so it should sting

const DOLL_WALK_TIME := 3.0               # GDD
const DOLL_WALK_CD := 5.0                 # GDD
const DOLL_SLASH_CD := 2.0                # GDD
const DOLL_SPEED := 275.0 * S             # GUESS: a little faster than the body
const DOLL_SLASH_WINDUP := 0.22           # GUESS
const DOLL_SLASH_RANGE := 56.0 * S        # GUESS
const DOLL_DAMAGE := 11.0                   # GUESS

const CANDLE_WALK_TIME := 5.0             # GDD
const CANDLE_SPEED := 235.0 * S           # GUESS: a little slower than the body
const CANDLE_FLAME_WINDUP := 0.32         # GUESS
const CANDLE_FLAME_RANGE := 145.0 * S     # GUESS
const CANDLE_FLAME_ANGLE := 28.0          # GUESS
const CANDLE_DAMAGE := 16.0               # GUESS

const PAINTING_WALK_TIME := 3.0           # GDD
const PAINTING_WALK_CD := 3.0             # GDD
const PAINTING_PORTAL_TIME := 3.0         # GDD
const PAINTING_PORTAL_CD := 10.0          # GDD
const PAINTING_FRIGHT := 6.0              # GUESS: nor is falling through a picture
const PAINTING_SPEED := 215.0 * S         # GUESS
const PAINTING_BREAK_HITS := 3            # GUESS: the same as a locked door

const LAMP_CD := 10.0                     # GDD
const LAMP_DARK_TIME := 3.0               # GDD
const LAMP_FRIGHT := 4.0                  # GUESS: being plunged into the dark is no fun
const LAMP_RANGE := 320.0 * S             # GUESS: "nearby"

const PIANO_CD := 5.0                     # GDD
const PIANO_CHARGE := 0.9                 # GUESS
const PIANO_RADIUS := 185.0 * S           # GUESS
const PIANO_WAVE_SPEED := 460.0 * S       # GUESS
const PIANO_DAMAGE := 14.0                # GUESS

# --- Door: terrain control --------------------------------------------------
const DOOR_TOGGLE_CD := 0.5               # GDD
const DOOR_LOCK_CD := 1.0                 # GDD
const DOOR_LOCK_TIME := 2.0               # GDD
const DOOR_BREAK_HITS := 3                # GUESS
const DOOR_BUMP_COOLDOWN := 0.35          # GUESS: so one shove is one hit

# --- Clock: zone control + the time-scaling tech risk -----------------------
const CLOCK_AURA_TIME := 5.0              # GDD
const CLOCK_AURA_CD := 5.0                # GDD
const CLOCK_AURA_RADIUS := 165.0 * S      # GUESS
static var CLOCK_SLOW_FACTOR := 0.45      # GUESS                                 [settings]
const CLOCK_TICK_DAMAGE := 3.0            # GUESS
const CLOCK_TICK_CD := 2.0                # GDD

# --- The room ---------------------------------------------------------------
## Kept in design units as well, because the layout in world.gd reads much
## better as whole pixels ("doorway 404..524") than as metres.
const ROOM_W_DU := 1600.0
const ROOM_H_DU := 900.0
const WALL_DU := 24.0
const ROOM_W := ROOM_W_DU * S
const ROOM_H := ROOM_H_DU * S
const WALL := WALL_DU * S

# --- 3D presentation --------------------------------------------------------
## Heights have no 2D ancestor. Walls are full height because the camera now
## stands in the room; the shared-screen view squashes them back down instead.
const STOREY := 4.0                       # floor to floor, in a house with more than one
const LIFT_SPEED := 9.0                   # GUESS: a ghost going up through a ceiling, m/s
const WALL_HEIGHT := 3.4                  # ceilings, now that the camera is indoors
const BODY_RADIUS := 16.0 * S             # matches the 2D body collision circle
const BODY_HEIGHT := 1.2
const GHOST_FLOAT := 0.95                 # ghosts hover; the shadow ring grounds them
const PROJECTILE_Y := 0.6                 # low enough that a fallen shelf stops a book

## The shared-screen camera only: a screen with one player on it uses the
## third-person rig in camera_rig.gd. CAM_TILT_DEG pivots this one back around
## the house's centre; aim is raycast onto the floor, so any tilt stays correct.
##
## The lens is long and the camera is far back, rather than wide and close. Both
## frame the same 40 x 22.5 m, but a wide one makes the walls lean so hard at the
## screen edge that the top and bottom rooms disappear under their own walls.
static var CAM_HEIGHT := 31.0             #                                       [settings]
static var CAM_TILT_DEG := 24.0            #                                       [settings]
const CAM_FOV := 46.0

const PLAYER_COLORS: Array[Color] = [
	Color(0.35, 0.78, 1.00),   # cyan
	Color(1.00, 0.45, 0.42),   # coral
	Color(0.62, 1.00, 0.52),   # green
	Color(1.00, 0.82, 0.35),   # amber
	Color(0.80, 0.55, 1.00),   # violet
	Color(1.00, 0.55, 0.85),   # rose
	Color(0.35, 0.95, 0.80),   # teal
	Color(1.00, 0.62, 0.28),   # pumpkin
]
