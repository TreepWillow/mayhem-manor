extends Node

## Bots play whole matches against each other, headless and faster than real
## time, and the numbers that matter to the balance argument fall out.
##
##   godot --headless --fixed-fps 60 --path . scenes/botsim.tscn
##
## SIM_MATCHES (6), SIM_BOTS (4), SIM_SKILL (0-2, 1), SIM_MODE (koth|fragments),
## SIM_MAP (manor|nursery|cellars), SIM_MOVE (movement speed)
##
## Exits non-zero if a match cannot be finished, so it doubles as a soak test.

const LIMIT := 900.0          # game seconds before a match counts as stuck

func _env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return v if not v.is_empty() else fallback

func _ready() -> void:
	Settings.ignore_saved = true
	Match.style = "watch"
	Match.bots = int(_env("SIM_BOTS", "4"))
	Match.difficulty = int(_env("SIM_SKILL", "1"))
	Match.mode = _env("SIM_MODE", "koth")
	Match.map = _env("SIM_MAP", "manor")
	Tuning.MOVE_SPEED = float(_env("SIM_MOVE", str(Tuning.MOVE_SPEED)))
	var matches := int(_env("SIM_MATCHES", "6"))
	var stuck := 0
	var lengths: Array = []
	var holds: Array = []
	var blocks := 0
	var hits := 0
	var rooms := {}
	for m in matches:
		var w := World.new()
		add_child(w)
		var last_ex := 0
		var since := 0.0
		while w.winner == null and w.elapsed < LIMIT:
			await get_tree().process_frame
			if w.exchanges != last_ex:
				last_ex = w.exchanges
				holds.append(w.elapsed - since)
				since = w.elapsed
			_sample(w)
			rooms[w.room_at(w.host_body.global_position)] = true
		if w.winner == null:
			stuck += 1
		lengths.append(w.elapsed)
		blocks += w.stat_blocks
		hits += w.stat_hits
		print("  match %d: %s in %.0fs, %d exchanges" % [m + 1,
			w.winner.label() if w.winner else "NOBODY", w.elapsed, w.exchanges])
		w.queue_free()
		_was_ready.clear()
		await get_tree().process_frame
	holds.sort()
	print("%s  bots %d  skill %s  mode %s" % [Match.map, Match.bots, Match.DIFFICULTY[Match.difficulty], Match.mode])
	print("match length   mean %.0fs" % _mean(lengths))
	if not holds.is_empty():
		print("possession     mean %.1fs  median %.1fs  shortest %.1fs  longest %.1fs" % [
			_mean(holds), holds[holds.size() / 2], holds[0], holds[-1]])
	print("hits %d  blocked %d (%.0f%%)  rooms the body visited %d/%d" % [hits, blocks,
		100.0 * blocks / maxf(hits + blocks, 1), rooms.size(), Maps.room_count(Match.map)])
	var total := 0.0
	for k in _time:
		total += _time[k]
	var parts: Array = []
	for k in _time:
		parts.append("%s %.0f%%" % [k, 100.0 * _time[k] / maxf(total, 1.0)])
	parts.sort()
	print("ghost time     %s" % ", ".join(parts))
	print("shots fired    %s" % str(_shots))
	# Much above 15 and ghosts are flitting between furniture instead of haunting it.
	print("moved in       %.1f times per ghost per minute" % (
		60.0 * Sfx.plays.get("possess", 0) / maxf(lengths.reduce(func(a, b): return a + b, 0.0) * Match.bots, 1.0)))
	print("stuck matches: %d" % stuck)
	get_tree().quit(1 if stuck > 0 else 0)

## Where ghosts spend their evening, and how often they pull the trigger.
var _time := {}
var _shots := {}
var _was_ready := {}

func _sample(w: World) -> void:
	for p in w.players:
		var key := ""
		if p.state == Player.State.GHOST:
			key = "travelling"
		elif p.state == Player.State.POSSESSING and is_instance_valid(p.possessed):
			var near: bool = p.possessed.dist_to_body() < 6.0
			key = "%s %s" % [p.possessed.display_name, "in range" if near else "waiting"]
		if not key.is_empty():
			_time[key] = _time.get(key, 0.0) + 1.0
	for o in w.objects:
		if o is ObjMirror:
			continue
		var ready_now: bool = is_instance_valid(o) and o.is_ready()
		if _was_ready.get(o, true) and not ready_now:
			_shots[o.display_name] = _shots.get(o.display_name, 0) + 1
		_was_ready[o] = ready_now

func _mean(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)
