class_name GhostPower
extends RefCounted

## The two abilities a Ghost Role has while it is not inside anything, straight
## from the designer's notes (obsidian-vault/Ghost Roles.md):
##
##   Shade        Teleport to where you point.  Shadow Clone, for Sanity.
##   Poltergeist  Haunt the nearest thing, on charges.  Haunt everything near, for Sanity.
##   Wraith       Chase, a burst of speed.  Manifest, for Sanity: seen, slowed, then a blast.
##   Banshee      Shriek and Lullaby have names but no effects yet, so: nothing.
##
## The host runs all of it. A client keeps one of these too, filled in from
## snapshots, so its HUD can say what is ready.

const PRIMARY := 0
const SECONDARY := 1

var me: Player
var cd := [0.0, 0.0]
var charges := Tuning.HAUNT_CHARGES
var _refill := 0.0
## Wraith: seconds of Chase left; whether the body has just shrugged one off.
var chase := 0.0
var stung := false
## Wraith: seconds until it goes off. Everybody is told this one.
var manifest := 0.0
var manifests := 0

func _init(p: Player) -> void:
	me = p

func names() -> Array:
	match me.ghost_role_id:
		"shade": return ["Teleport", "Shadow clone"]
		"poltergeist": return ["Haunt", "Haunt all near"]
		"wraith": return ["Chase", "Manifest"]
	return ["", ""]

func has(slot: int) -> bool:
	return not (names()[slot] as String).is_empty()

## Only the second ability costs Sanity, and that is Sanity you would have
## started your next turn as the body with.
func cost(slot: int) -> float:
	if slot == PRIMARY:
		return 0.0
	match me.ghost_role_id:
		"shade": return Tuning.CLONE_COST
		"poltergeist": return Tuning.MASS_HAUNT_COST
		"wraith": return Tuning.MANIFEST_COST
	return 0.0

## While looking round before the match, only what gets you about.
func waits(slot: int) -> bool:
	return me.world.prep > 0.0 and (slot == SECONDARY or not me.ghost_role_id in ["shade", "wraith"])

func ready(slot: int) -> bool:
	if waits(slot):
		return false
	if not has(slot) or cd[slot] > 0.0 or manifest > 0.0 or me.sanity < cost(slot) + Tuning.SANITY_FLOOR:
		return false
	return me.ghost_role_id != "poltergeist" or slot == SECONDARY or charges > 0

## What the HUD says under its name: what it does, or why it will not.
func hint(slot: int) -> String:
	if waits(slot):
		return "When the match begins"
	if cd[slot] > 0.0:
		return "Ready in %.1f" % cd[slot]
	var price := "%d Sanity. " % int(cost(slot)) if cost(slot) > 0.0 else ""
	if cost(slot) > 0.0 and me.sanity < cost(slot) + Tuning.SANITY_FLOOR:
		return "Needs %d Sanity" % int(cost(slot) + Tuning.SANITY_FLOOR)
	match me.ghost_role_id:
		"shade":
			return ["Jump to where you point", price + "Hunts the body and strikes once"][slot]
		"wraith":
			return ["A burst of speed", price + "Be seen, then go off like a bomb"][slot]
		"poltergeist":
			if slot == SECONDARY:
				return price + "Arms everything around you"
			var o := haunt_target()
			if charges == 0:
				return "No charges left. One is on its way"
			return ("Arms the %s. " % o.display_name.to_lower() if o != null else "Get near some furniture. ") + "%d of %d left" % [charges, Tuning.HAUNT_CHARGES]
	return ""

## 0..1: how far it has got towards being ready again.
func recovered(slot: int) -> float:
	var full: float = {"shade": [Tuning.TELEPORT_CD, Tuning.CLONE_CD], "wraith": [Tuning.CHASE_CD, Tuning.MANIFEST_CD],
		"poltergeist": [1.0, Tuning.MASS_HAUNT_CD]}.get(me.ghost_role_id, [1.0, 1.0])[slot]
	return clampf(1.0 - cd[slot] / full, 0.0, 1.0)

## How much faster or slower than usual this ghost is going.
func pace() -> float:
	return (Tuning.CHASE_SPEED if chase > 0.0 else 1.0) * (Tuning.MANIFEST_SPEED if manifest > 0.0 else 1.0)

# ---------------------------------------------------------------------------
# Host only
# ---------------------------------------------------------------------------

func tick(delta: float) -> void:
	for i in 2:
		cd[i] = maxf(0.0, cd[i] - delta)
	chase = maxf(0.0, chase - delta)
	if charges < Tuning.HAUNT_CHARGES:
		_refill += delta
		if _refill >= Tuning.HAUNT_RECHARGE:
			_refill = 0.0
			charges += 1
	if manifest > 0.0:
		manifest -= delta
		if manifest <= 0.0:
			manifest = 0.0
			var hb := me.world.host_body
			if World.flat_dist(me.global_position, hb.global_position) <= Tuning.MANIFEST_RADIUS \
					and me.world.open_between(me.global_position, hb.global_position):
				hb.take_damage(Tuning.MANIFEST_DAMAGE, me, "manifest")

func use(slot: int) -> void:
	if not ready(slot):
		return
	var w := me.world
	match [me.ghost_role_id, slot]:
		["shade", PRIMARY]:
			me.global_position = landing()
			cd[0] = Tuning.TELEPORT_CD
		["shade", SECONDARY]:
			w.spawn_clone(me)
			cd[1] = Tuning.CLONE_CD
		["poltergeist", PRIMARY]:
			var o := haunt_target()
			if o == null:
				return
			o.haunt(me, Tuning.HAUNT_TIME)
			charges -= 1
		["poltergeist", SECONDARY]:
			var any := false
			for o in w.objects:
				if is_instance_valid(o) and o.can_haunt() and World.flat_dist(o.global_position, me.global_position) <= Tuning.HAUNT_RADIUS:
					o.haunt(me, Tuning.MASS_HAUNT_TIME)
					any = true
			if not any:
				return
			cd[1] = Tuning.MASS_HAUNT_CD
		["wraith", PRIMARY]:
			chase = Tuning.CHASE_TIME
			cd[0] = Tuning.CHASE_CD
		["wraith", SECONDARY]:
			manifest = Tuning.MANIFEST_TIME
			manifests += 1
			chase = 0.0
			cd[1] = Tuning.MANIFEST_CD
	me.sanity -= cost(slot)

## The body wins the race, or you do: either way you stop being a bomb.
func stop() -> void:
	chase = 0.0
	manifest = 0.0

## A hit about to land, after anything the body has done to deserve it.
func sharpen(amount: float) -> float:
	if not stung:
		return amount
	stung = false
	return amount * Tuning.WRAITH_GRUDGE

# ---------------------------------------------------------------------------
# Either side
# ---------------------------------------------------------------------------

## Where Teleport would put you: where you point, but still in the house.
func landing() -> Vector3:
	var from := World.feet(me.global_position)
	var to := World.flat(me.input.aim_spot(from, me.world.camera) - from)
	var dir := to.normalized()
	var far := minf(to.length(), Tuning.TELEPORT_RANGE)
	# Shorten it rather than sliding along the wall, so it always goes where aimed.
	var edge := Tuning.WALL * 1.5
	for a in [["x", Tuning.ROOM_W], ["z", Tuning.ROOM_H]]:
		var d: float = dir[a[0]]
		if absf(d) > 0.001:
			far = minf(far, maxf(0.0, ((a[1] - edge if d > 0.0 else edge) - from[a[0]]) / d))
	return from + dir * far

## The nearest thing a Poltergeist could arm from here.
func haunt_target() -> Possessable:
	var best: Possessable = null
	var least := Tuning.HAUNT_RADIUS
	for o in me.world.objects:
		if is_instance_valid(o) and o.can_haunt():
			var d := World.flat_dist(o.global_position, me.global_position)
			if d < least:
				least = d
				best = o
	return best

func net_state() -> Array:
	return [cd[0], cd[1], charges, stung, chase]

func apply_net(s: Array) -> void:
	cd = [s[0], s[1]]
	charges = s[2]
	stung = s[3]
	chase = s[4]
