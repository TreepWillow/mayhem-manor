class_name Match
extends RefCounted

## What kind of offline match to stand up. The online equivalent is Net.config;
## World asks whichever one applies, so nothing else has to care.
##
##   "local"  shared screen, two keyboards plus gamepads -- the original build,
##            and the default, so the self-test keeps standing up what it always did
##   "solo"   one human and a houseful of bots
##   "watch"  bots only: the menu backdrop and the balance simulation

const PATH := "user://solo.cfg"
const DIFFICULTY := ["Timid", "Restless", "Vengeful"]
## Eight is the design's ceiling, and one seat is yours.
const MAX_BOTS := 7

static var style := "local"
static var bots := 3
static var difficulty := 1
static var mode := "koth"
static var map := "manor"
## Three is over in about 13 seconds against bots, and six in 45.
static var fragments := 8
static var body_role := "cleric"
static var ghost_role := "shade"

## The guided match: see scripts/tutorial.gd.
static var tutorial := false
static var _before := []
static var open_bots := false        # the menu should open on the bot match card

static func start_tutorial() -> void:
	_before = [bots, mode, map, body_role, ghost_role]
	style = "solo"
	bots = 1
	mode = "koth"
	map = "manor"
	body_role = "cleric"
	ghost_role = "shade"
	tutorial = true

## Back at the menu: what they had chosen for their own matches is as it was.
static func end_tutorial() -> void:
	tutorial = false
	if not _before.is_empty():
		bots = _before[0]
		mode = _before[1]
		map = _before[2]
		body_role = _before[3]
		ghost_role = _before[4]
		_before = []

const BOT_NAMES := ["Mortimer", "Agatha", "Ignatius", "Prudence", "Barnaby",
	"Winifred", "Cornelius", "Ottoline"]

static func has_bots() -> bool:
	return style != "local"

static func load_saved() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	bots = clampi(int(c.get_value("solo", "bots", bots)), 1, MAX_BOTS)
	difficulty = clampi(int(c.get_value("solo", "difficulty", difficulty)), 0, 2)
	mode = "fragments" if c.get_value("solo", "mode", mode) == "fragments" else "koth"
	map = str(c.get_value("solo", "map", map))
	if not map in Maps.ORDER:
		map = "manor"
	fragments = clampi(int(c.get_value("solo", "fragments", fragments)), 1, Maps.room_count(map))
	body_role = Roles.body_role(str(c.get_value("solo", "body_role", body_role))).id
	ghost_role = Roles.ghost_role(str(c.get_value("solo", "ghost_role", ghost_role))).id

static func save() -> void:
	var c := ConfigFile.new()
	for k in ["bots", "difficulty", "mode", "map", "fragments", "body_role", "ghost_role"]:
		c.set_value("solo", k, {"bots": bots, "difficulty": difficulty, "mode": mode, "map": map,
			"fragments": fragments, "body_role": body_role, "ghost_role": ghost_role}[k])
	c.save(PATH)
