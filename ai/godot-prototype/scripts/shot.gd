extends Node

## Dev tool: load a scene, wait, save a PNG, quit.
##
##   SHOT_OUT=/tmp/a.png SHOT_AT=3 godot --path . scenes/shot.tscn
##
## SHOT_SCENE   scene to load                  (default: the match)
## SHOT_AT      seconds before the capture, comma-separated for several
## SHOT_BOTS    bots in the match; SHOT_VIEW "follow" or "overview"

func _ready() -> void:
	var path := OS.get_environment("SHOT_SCENE")
	if path.is_empty():
		path = "res://scenes/main.tscn"
	add_child(load(path).instantiate())
	var out := OS.get_environment("SHOT_OUT")
	var at := 0.0
	var n := 0
	for s in OS.get_environment("SHOT_AT").split(",", false):
		await get_tree().create_timer(maxf(float(s) - at, 0.05)).timeout
		at = float(s)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.replace(".png", "_%d.png" % n))
		n += 1
	print("shots: %d  fps: %d" % [n, Engine.get_frames_per_second()])
	get_tree().quit()
