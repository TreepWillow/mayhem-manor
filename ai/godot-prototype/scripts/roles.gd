class_name Roles
extends RefCounted

## The role catalogs, as far as the design notes actually specify them.
##
## ai/notes/Lobby and Match Settings.md: every player picks BOTH a Body Role and
## a Ghost Role in the lobby; the pair is locked for the match, persists across
## every possession, and duplicates between players are allowed.
##
## The notes describe what each role is FOR but give no numbers, so every
## modifier here is a GUESS -- picked to make the choice legible in a match, not
## because anything says it is right. They are deliberately small: a role should
## colour how you play, and at this stage nothing is tuned enough for a role to
## decide a match on its own.
##
## Two entries carry known holes from the catalogs and are marked in the lobby:
## the Banshee is written as a placeholder, and the Paranormal Investigator's
## miss penalty is undefined (see ai/notes/Balance Concerns.md).

const DEFAULT_MODS := {
	"move": 1.0,            # walk/run speed, ghost or body
	"regen": 1.0,           # ghost sanity regen
	"drain": 1.0,           # body sanity drain
	"possess_range": 1.0,
	"dodge_cd": 1.0,        # multiplier on BOTH dodge cooldowns
	"dodge_iframes": 1.0,
	"damage": 1.0,          # damage this ghost's objects deal
	"dust": 1.0,            # how much dust a running ghost leaves behind
}

static func body_roles() -> Array:
	return [
		{"id": "cleric", "name": "Cleric",
		 "blurb": "Holds out longer; the body drains more slowly.",
		 "mods": {"drain": 0.85}},
		{"id": "investigator", "name": "Paranormal Investigator",
		 "blurb": "Reads the manor better -- recovers from a bad dodge faster.",
		 "warn": "Notes define no miss penalty for this role yet.",
		 "mods": {"dodge_cd": 0.8}},
		{"id": "little_girl", "name": "Little Girl",
		 "blurb": "Small and quick, and harder to wear down.",
		 "mods": {"move": 1.10, "drain": 0.95}},
		{"id": "medium", "name": "Medium",
		 "blurb": "Senses the swing coming; dodges cover a noticeably longer window.",
		 "mods": {"dodge_iframes": 1.30}},
		{"id": "athlete", "name": "Athlete",
		 "blurb": "Outruns the house. Fastest body, quickest back on its feet.",
		 "mods": {"move": 1.15, "dodge_cd": 0.9}},
	]

static func ghost_roles() -> Array:
	return [
		{"id": "shade", "name": "Shade",
		 "blurb": "The assassin. Fast, and leaves barely any dust for the body to read.",
		 "mods": {"move": 1.15, "dust": 0.4}},
		{"id": "poltergeist", "name": "Poltergeist",
		 "blurb": "The trapper. Takes hold of furniture from well outside arm's reach.",
		 "mods": {"possess_range": 1.9}},
		{"id": "wraith", "name": "Wraith",
		 "blurb": "The brawler. Everything it possesses hits harder.",
		 "mods": {"damage": 1.25}},
		{"id": "banshee", "name": "Banshee",
		 "blurb": "Recovers Sanity quickly between attempts.",
		 "warn": "Placeholder in the catalog: Shriek and Lullaby are undefined.",
		 "mods": {"regen": 1.6}},
	]

static func body_role(id: String) -> Dictionary:
	return _find(body_roles(), id)

static func ghost_role(id: String) -> Dictionary:
	return _find(ghost_roles(), id)

static func _find(list: Array, id: String) -> Dictionary:
	for r in list:
		if r.id == id:
			return r
	return list[0]

## A modifier, defaulted when the role does not mention it.
static func mod(role: Dictionary, key: String) -> float:
	var mods: Dictionary = role.get("mods", {})
	if mods.has(key):
		return float(mods[key])
	if DEFAULT_MODS.has(key):
		return float(DEFAULT_MODS[key])
	return 1.0
