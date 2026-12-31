class_name NetView
extends RefCounted

## What a guest sees of the host's match, made smooth.
##
## Snapshots leave the host at an even rate and arrive at an uneven one. Showing
## each as it lands is what stutter IS, so they wait here for a moment instead --
## as short a one as the line allows -- and are played back at the pace they were
## made, with everything that moves drawn part-way between two of them.
##
## The guest's own ghost or body is the exception. It cannot wait for the host to
## say it moved, so the same rules move it here straight away, and what the host
## says later is only used to nudge it back when the two disagree.

const LEAST := 40.0              # ms behind the newest snapshot, at best...
const MOST := 220.0              # ...and at worst
const RECENT := 150              # snapshots, so five seconds
const JUMP := 2.0                # metres between two snapshots: a teleport, so no in-between

var world: World
var _queue := []                 # [{t, ...}], the first is the one on screen
var _applied := -1.0
var _newest := -1.0
var _offsets := []               # recent (our clock - host's clock at sending)
var _gaps := []                  # and how much host time each one covers, with any lost before it
var _shown_at := -1.0            # the host time being shown, ms
var _margin := LEAST
var _last_ms := 0.0
var _trail := []                 # [our ms, where we had put ourselves]
var _sent_at := {}               # input number -> our ms
var _off := Vector3.ZERO         # how wrong we turned out to be, still to be paid off

func _init(p_world: World) -> void:
	world = p_world

static func now() -> float:
	return Time.get_ticks_usec() / 1000.0

## The host's clock as it is on this screen, for the host to know how far behind
## we are when we press something.
func showing() -> float:
	return _shown_at

func arrived(s: Dictionary) -> void:
	if not _queue.is_empty() and s.t <= _queue[-1].t:
		return
	var rows := {}
	for r in s.o:
		rows[r[0]] = r
	s["rows"] = rows
	_gaps.append(s.t - _newest if _newest > 0.0 else 1000.0 / World.SNAPSHOT_HZ)
	_newest = s.t
	_queue.append(s)
	_offsets.append(now() - s.t)
	if _offsets.size() > RECENT:
		_offsets.pop_front()
		_gaps.pop_front()
	_check_ourselves(s)

## Every frame: move the clock on, and draw whatever it says.
func play() -> void:
	var ms := now()
	var dt := ms - _last_ms if _last_ms > 0.0 else 16.0
	_last_ms = ms
	if _queue.is_empty():
		return
	# The quickest recent arrival says how far away the host is. The one that came
	# longest after the one before it had been used up, whether it was late or
	# followed one that got lost, says how long we have to wait to never run dry.
	var base: float = _offsets.min()
	var dry := 0.0
	for i in _offsets.size():
		dry = maxf(dry, _offsets[i] - base + _gaps[i])
	_margin = lerpf(_margin, clampf(dry + 6.0, LEAST, MOST), 0.02 if _offsets.size() > 20 else 0.3)
	var want := ms - base - _margin
	if _shown_at < 0.0 or absf(want - _shown_at) > 400.0:
		_shown_at = want
	else:
		_shown_at += dt                                # an even pace, eased towards where it should be
		_shown_at += (want - _shown_at) * minf(1.0, dt / 700.0)

	while _queue.size() > 1 and _queue[1].t <= _shown_at:
		_queue.pop_front()
		_apply(_queue[0])
	if _applied < 0.0:
		_apply(_queue[0])
	if _queue.size() > 1 and _applied == _queue[0].t:
		var a: Dictionary = _queue[0]
		var b: Dictionary = _queue[1]
		world.blend_snapshots(a, b, clampf((_shown_at - a.t) / maxf(b.t - a.t, 1.0), 0.0, 1.0))

func _apply(s: Dictionary) -> void:
	# Puffs of dust are told of once, so none may be skipped along the way.
	_applied = s.t
	world.apply_snapshot(s)

static func between(ax: float, az: float, bx: float, bz: float, f: float, ay := 0.0, by := 0.0) -> Vector3:
	var a := Vector3(ax, ay, az)
	if is_nan(bx) or is_nan(ax):
		return a
	var b := Vector3(bx, by, bz)
	return a if a.distance_to(b) > JUMP else a.lerp(b, f)

# ---------------------------------------------------------------------------
# Ourselves
# ---------------------------------------------------------------------------

func sent(n: int) -> void:
	_sent_at[n] = now()

## Call after moving ourselves, with where that put us.
func moved_to(at: Vector3) -> void:
	_trail.append([now(), at])
	while _trail.size() > 2 and _trail[0][0] < now() - 1500.0:
		_trail.pop_front()

func forget() -> void:
	_trail.clear()
	_off = Vector3.ZERO

## The host says where we were when it last heard from us. Look up where we had
## thought we were at that moment; the difference is our mistake.
func _check_ourselves(s: Dictionary) -> void:
	var me := world.local_player()
	if me == null or _trail.is_empty() or not s.has("ack"):
		return
	var n: int = s.ack[0]
	if not _sent_at.has(n):
		return
	var at: float = _sent_at[n] + s.ack[1]
	for old in _sent_at.keys():
		if old < n:
			_sent_at.erase(old)
	var body: bool = s.b[2] == me.index
	if body != (me.state == Player.State.BODY) or s.p[me.index][1] != int(me.state):
		return
	var said := Vector3(s.b[0], s.b[5], s.b[1]) if body else Vector3(s.p[me.index][3], s.p[me.index][9], s.p[me.index][4])
	_off = said - _where_at(at)

func _where_at(ms: float) -> Vector3:
	for i in range(_trail.size() - 1, 0, -1):
		if _trail[i - 1][0] <= ms:
			var f := clampf((ms - _trail[i - 1][0]) / maxf(_trail[i][0] - _trail[i - 1][0], 0.001), 0.0, 1.0)
			return (_trail[i - 1][1] as Vector3).lerp(_trail[i][1], f)
	return _trail[0][1]

## This frame's share of putting it right: all of it for a teleport, a sliver for
## a slip, nothing for a hair's breadth.
func correction(delta: float) -> Vector3:
	var by := Vector3.ZERO
	if _off.length() > JUMP:
		by = _off
	elif _off.length() > 0.02:
		by = _off * (1.0 - exp(-7.0 * delta))
	if by != Vector3.ZERO:
		_off -= by
		for e in _trail:
			e[1] += by
	return by
