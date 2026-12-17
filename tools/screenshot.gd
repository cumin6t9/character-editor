extends SceneTree
## Render the main scene for a few frames and save a PNG.
## Usage: godot --path . -s tools/screenshot.gd -- <output.png>
## Needs a display (or Xvfb); headless dummy rendering produces no image.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "screenshot.png"
	var scene: PackedScene = load("res://scenes/main.tscn")
	var inst := scene.instantiate()
	root.add_child(inst)
	for i in 30:
		await process_frame
	# Pose mid-wave so the shot shows the editor doing something.
	if inst.has_method("_apply_timeline"):
		inst.playhead = 1.0
		inst._apply_timeline()
	for i in 10:
		await process_frame
	var img := root.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("screenshot: no image (dummy rendering?)")
		quit(1)
		return
	var err := img.save_png(out)
	print("screenshot saved: ", out, " err=", err)
	quit(0 if err == OK else 1)
