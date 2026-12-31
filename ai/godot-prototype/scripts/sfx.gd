extends Node

## Every sound in the game. Autoloaded as Sfx.
##
## Sounds are triggered by what a screen can SEE change -- a trunk starting its
## wind-up, the body losing Sanity -- never by the host's rules code directly,
## so an online client hears exactly what a local player does.

const DIR := "res://audio/"

var _streams := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _next := 0
var _next_flat := 0
var _music: AudioStreamPlayer
var _heat: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _track := ""
var _want_heat := 0.0
## The menu's backdrop match plays silently.
var muted := false

static var music_volume := 0.8
static var sfx_volume := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_buses()
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 5.0
		p.max_distance = 34.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 7000.0
		add_child(p)
		_pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_flat.append(p)
	_music = _stream_player("Music")
	_heat = _stream_player("Music")
	_rain = _stream_player("Ambience")

func _stream_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func _build_buses() -> void:
	for b in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.55
	hall.damping = 0.6
	hall.wet = 0.16
	hall.dry = 0.95
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), hall)
	# Telegraphs have to be heard: loud effects push the music down for a moment.
	var duck := AudioEffectCompressor.new()
	duck.sidechain = "SFX"
	duck.threshold = -22.0
	duck.ratio = 3.5
	duck.attack_us = 4000.0
	duck.release_ms = 260.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), duck)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	apply_volumes()

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sfx_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(maxf(sfx_volume * 0.8, 0.0001)))

func stream(id: String) -> AudioStream:
	if not _streams.has(id):
		var path := DIR + id + ".ogg"
		_streams[id] = load(path) if ResourceLoader.exists(path) else null
	return _streams[id]

## Play at a place in the manor.
func at(id: String, pos: Vector3, db := 0.0, vary := 0.07) -> void:
	var s := stream(id)
	if muted or s == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.global_position = pos + Vector3(0, 0.8, 0)
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	p.play()

## Play to the player rather than in the room: menus, and things about you.
func ui(id: String, db := 0.0, vary := 0.0) -> void:
	var s := stream(id)
	if s == null:
		return
	var p := _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	p.play()

## A loop that lives on a node, e.g. a clock's tick. Freed with it.
func loop_on(id: String, node: Node3D, db := 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.unit_size = 2.2
	p.max_distance = 12.0
	p.volume_db = db
	p.stream = _looped(id)
	node.add_child(p)
	if p.stream != null and not muted:
		p.play(randf() * p.stream.get_length())
	return p

func _looped(id: String) -> AudioStream:
	var s := stream(id)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s

## "menu", "game", or "" for silence. The game track has a second layer, in
## sync with the first, that fades up as things get desperate.
func music(track: String) -> void:
	if track == _track:
		return
	_track = track
	_music.stop()
	_heat.stop()
	_want_heat = 0.0
	if track.is_empty():
		return
	_music.stream = _looped("music_" + track)
	_heat.stream = _looped("music_%s_heat" % track)
	if _music.stream != null:
		_music.play()
	if _heat.stream != null:
		_heat.volume_db = -60.0
		_heat.play()
	if _rain.stream == null:
		_rain.stream = _looped("rain")
	if _rain.stream != null and not _rain.playing:
		_rain.volume_db = -9.0
		_rain.play()

func heat(amount: float) -> void:
	_want_heat = clampf(amount, 0.0, 1.0)

func _process(delta: float) -> void:
	if _heat.playing:
		var now := db_to_linear(_heat.volume_db)
		_heat.volume_db = linear_to_db(maxf(move_toward(now, _want_heat, delta * 0.7), 0.0001))
