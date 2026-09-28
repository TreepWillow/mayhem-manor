class_name Tuning
extends RefCounted

## Every tunable number in the prototype, in one place.
##
## The whole point of this build is to find out how these feel, so they are
## constants in one file rather than scattered through the entity scripts.
## Values marked GDD come straight from the design notes; values marked GUESS
## had no number written anywhere and were invented to make the thing run.

# --- Sanity economy (GDD: ai/notes/Sanity System.md) -------------------------
const SANITY_MAX := 100.0                 # GDD
const SANITY_START := 100.0               # GDD
const BODY_PASSIVE_DRAIN := 2.0           # GUESS: per second, "slowly decrease"
const GHOST_REGEN := 1.0                  # GDD: 1 sanity per second

## Catch-up regen: +1/sec per body exchange sat out, reset on taking the body.
## Prototype Scope Proposal says ship flat first and add this once matches are
## big enough for lockout to be observable. Flip to true to try it.
const CATCHUP_ENABLED := false            # GDD (deferred)
const CATCHUP_PER_EXCHANGE := 1.0         # GDD

# --- Movement ---------------------------------------------------------------
const BODY_SPEED := 250.0                 # GUESS
const GHOST_WALK_SPEED := 175.0           # GUESS
const GHOST_RUN_SPEED := 330.0            # GUESS (running leaves dust)
const DUST_INTERVAL := 0.055              # GUESS
const DUST_LIFETIME := 0.9                # GUESS

# --- Dodge (GDD: ai/notes/Combat and Dodge.md) ------------------------------
const DODGE_IFRAMES := 0.5                # GDD
const DODGE_CD_BLOCKED := 1.0             # GDD
const DODGE_CD_MISSED := 5.0              # GDD -- Balance Concerns argues for ~2.0
const ROLL_SPEED := 560.0                 # GUESS
const ROLL_TIME := 0.22                   # GUESS

# --- Possession (GDD: ai/notes/Object System.md) ----------------------------
const POSSESS_RANGE := 48.0               # GDD: "close to it or touching"
const EJECT_LAUNCH_DIST := 190.0          # GUESS
const EJECT_LAUNCH_TIME := 0.35           # GUESS

# --- Win condition ----------------------------------------------------------
## The prototype substitutes "most body time" for fragments + escape, exactly as
## Prototype Scope Proposal suggests. Fragments are deliberately not built.
const WIN_BODY_SECONDS := 60.0

# --- Box: melee burst, tests telegraph reading ------------------------------
const BOX_WINDUP := 0.35                  # GUESS: the "Attacking" warning state
const BOX_LUNGE_TIME := 0.16              # GUESS
const BOX_RETURN_TIME := 0.5              # GUESS
const BOX_LUNGE_DIST := 200.0             # GUESS
const BOX_DAMAGE := 12.0                  # GUESS
const BOX_CD := 3.0                       # GDD
const BOX_HIT_RADIUS := 34.0              # GUESS

# --- Bookshelf: ranged chip + one-shot blocker ------------------------------
const SHELF_CD := 1.0                     # GDD
const SHELF_WINDUP := 0.18                # GUESS
const SHELF_MAGAZINE := 8                 # GDD says "finite", count is a GUESS
const BOOK_SPEED := 460.0                 # GUESS
const BOOK_DAMAGE := 5.0                  # GUESS
const BOOK_LIFETIME := 2.5                # GUESS
const SHELF_FALL_DAMAGE := 14.0           # GUESS
const SHELF_FALL_RADIUS := 78.0           # GUESS
const SHELF_BREAK_HITS := 3               # GUESS

# --- Door: terrain control --------------------------------------------------
const DOOR_TOGGLE_CD := 0.5               # GDD
const DOOR_LOCK_CD := 1.0                 # GDD
const DOOR_LOCK_TIME := 2.0               # GDD
const DOOR_BREAK_HITS := 3                # GUESS
const DOOR_BUMP_COOLDOWN := 0.35          # GUESS: so one shove is one hit

# --- Clock: zone control + the time-scaling tech risk -----------------------
const CLOCK_AURA_TIME := 5.0              # GDD
const CLOCK_AURA_CD := 5.0                # GDD
const CLOCK_AURA_RADIUS := 165.0          # GUESS
const CLOCK_SLOW_FACTOR := 0.45           # GUESS
const CLOCK_TICK_DAMAGE := 3.0            # GUESS
const CLOCK_TICK_CD := 2.0                # GDD

# --- Presentation -----------------------------------------------------------
const ROOM_W := 1600.0
const ROOM_H := 900.0
const WALL := 24.0

const PLAYER_COLORS: Array[Color] = [
	Color(0.35, 0.78, 1.00),   # cyan
	Color(1.00, 0.45, 0.42),   # coral
	Color(0.62, 1.00, 0.52),   # green
	Color(1.00, 0.82, 0.35),   # amber
]
