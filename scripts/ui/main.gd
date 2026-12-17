extends Node3D
## Character Editor slice 1 shell: orbit camera, procedural mannequin,
## pose joint editor (click select, drag rotate, XYZ sliders — drag and
## sliders edit the same PoseModel state and stay in sync), locks,
## undo/redo, pose catalogue save/load, timeline sequencer with
## pose/camera/property tracks, spring-chain demo, settings/keybinds.

const PoseModelScript := preload("res://scripts/pose/pose_model.gd")
const MannequinScript := preload("res://scripts/pose/mannequin.gd")
const TimelineScript := preload("res://scripts/timeline/timeline_model.gd")
const CatalogueScript := preload("res://scripts/core/catalogue_store.gd")
const UndoScript := preload("res://scripts/core/undo_stack.gd")
const SettingsScript := preload("res://scripts/core/settings.gd")
const SpringScript := preload("res://scripts/spring/spring_chain.gd")

var pose: PoseModel
var mannequin: Mannequin
var timeline: TimelineModel
var catalogue: CatalogueStore
var undo_stack: UndoStack
var settings: AppSettings
var spring: SpringChain
var spring_dots: Array = []

var camera: Camera3D
var cam_yaw := 25.0
var cam_pitch := -12.0
var cam_distance := 3.4
var cam_target := Vector3(0, 0.95, 0)

var selected_joint := "chest"
var _orbiting := false
var _dragging_joint := false
var _drag_moved := false

var playing := false
var playhead := 0.0

# UI refs
var joint_list: ItemList
var sliders: Array = []  # 3 HSlider
var slider_labels: Array = []
var lock_check: CheckBox
var pose_name_edit: LineEdit
var pose_list: ItemList
var time_slider: HSlider
var time_label: Label
var status_label: Label
var spring_slider: HSlider
var markers_check: CheckBox

func _ready() -> void:
	settings = AppSettings.new()
	pose = PoseModelScript.new(MannequinScript.JOINTS)
	timeline = TimelineScript.new()
	catalogue = CatalogueScript.new("user://catalogue.json")
	undo_stack = UndoScript.new()
	spring = SpringChain.new(9, 0.085)
	spring.amount = settings.spring_amount
	_build_world()
	_build_ui()
	_seed_timeline()
	_refresh_all()
	_set_status("Slice 1: drag a joint marker, or use the sliders. Right-drag orbits.")

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.58, 0.65)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mi.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.20, 0.21, 0.24)
	floor_mi.material_override = floor_mat
	add_child(floor_mi)
	mannequin = MannequinScript.new()
	add_child(mannequin)
	camera = Camera3D.new()
	add_child(camera)
	_update_camera()
	# Spring demo chain dots (anchored at the chest each frame).
	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color(0.95, 0.75, 0.30)
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in spring.point_count():
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.022
		s.height = 0.044
		mi.mesh = s
		mi.material_override = dot_mat
		add_child(mi)
		spring_dots.append(mi)
	spring.reset(_spring_anchor())

func _spring_anchor() -> Vector3:
	return mannequin.joint_world_position("chest") + Vector3(0.16, 0.18, -0.10)

func _update_camera() -> void:
	var yaw := deg_to_rad(cam_yaw)
	var pitch := deg_to_rad(cam_pitch)
	var offset := Vector3(
		sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * cam_distance
	camera.position = cam_target + offset
	camera.look_at(cam_target, Vector3.UP)

func _seed_timeline() -> void:
	var pose_track := timeline.ensure_track("Pose", "pose")
	var rest := PoseModelScript.new(MannequinScript.JOINTS)
	var wave := PoseModelScript.new(MannequinScript.JOINTS)
	wave.set_rotation("shoulder_l", Vector3(0, 0, 140))
	wave.set_rotation("elbow_l", Vector3(0, 0, 25))
	wave.set_rotation("head", Vector3(0, 18, 0))
	timeline.set_key(pose_track, 0.0, rest.to_dict())
	timeline.set_key(pose_track, 1.0, wave.to_dict())
	timeline.set_key(pose_track, 2.0, rest.to_dict())
	var cam_track := timeline.ensure_track("Camera", "camera")
	timeline.set_key(cam_track, 0.0,
		{"yaw": 25.0, "pitch": -12.0, "distance": 3.4, "target": [0, 0.95, 0]})
	timeline.set_key(cam_track, 2.0,
		{"yaw": -30.0, "pitch": -6.0, "distance": 2.8, "target": [0, 0.95, 0]})
	var prop_track := timeline.ensure_track("Spring amount", "property")
	timeline.set_key(prop_track, 0.0, 0.6)
	timeline.set_key(prop_track, 1.0, 1.4)
	timeline.set_key(prop_track, 2.0, 0.6)
	timeline.duration = 2.0
	timeline.loop = true

# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var left := _panel(root, 230)
	_heading(left, "Joints")
	joint_list = ItemList.new()
	joint_list.custom_minimum_size = Vector2(0, 300)
	for n in MannequinScript.JOINTS:
		joint_list.add_item(n)
	joint_list.item_selected.connect(func(i: int) -> void:
		_select_joint(MannequinScript.JOINTS[i]))
	left.add_child(joint_list)
	lock_check = CheckBox.new()
	lock_check.text = "Lock joint"
	lock_check.toggled.connect(func(on: bool) -> void:
		pose.set_locked(selected_joint, on)
		_refresh_sliders())
	left.add_child(lock_check)
	_heading(left, "Rotation (degrees)")
	for axis in 3:
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = ["X", "Y", "Z"][axis]
		lab.custom_minimum_size = Vector2(16, 0)
		row.add_child(lab)
		var slider := HSlider.new()
		slider.min_value = -180
		slider.max_value = 180
		slider.step = 0.5
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(_on_slider_changed.bind(axis))
		row.add_child(slider)
		var val := Label.new()
		val.custom_minimum_size = Vector2(44, 0)
		row.add_child(val)
		left.add_child(row)
		sliders.append(slider)
		slider_labels.append(val)
	var undo_row := HBoxContainer.new()
	_button(undo_row, "Undo", _do_undo)
	_button(undo_row, "Redo", _do_redo)
	_button(undo_row, "Reset pose", func() -> void:
		_push_undo()
		pose.reset()
		_refresh_all())
	left.add_child(undo_row)
	markers_check = CheckBox.new()
	markers_check.text = "Show joint markers"
	markers_check.button_pressed = settings.show_markers
	markers_check.toggled.connect(func(on: bool) -> void:
		settings.show_markers = on
		settings.persist()
		mannequin.set_markers_visible(on))
	left.add_child(markers_check)
	_heading(left, "Spring amount")
	spring_slider = HSlider.new()
	spring_slider.min_value = 0.0
	spring_slider.max_value = 2.0
	spring_slider.step = 0.05
	spring_slider.value = settings.spring_amount
	spring_slider.value_changed.connect(func(v: float) -> void:
		settings.spring_amount = v
		spring.amount = v
		settings.persist())
	left.add_child(spring_slider)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer)

	var right := _panel(root, 250)
	_heading(right, "Pose catalogue")
	pose_name_edit = LineEdit.new()
	pose_name_edit.placeholder_text = "Pose name"
	right.add_child(pose_name_edit)
	var cat_row := HBoxContainer.new()
	_button(cat_row, "Save pose", _save_pose)
	_button(cat_row, "Load pose", _load_pose)
	_button(cat_row, "Delete", _delete_pose)
	right.add_child(cat_row)
	pose_list = ItemList.new()
	pose_list.custom_minimum_size = Vector2(0, 160)
	pose_list.item_activated.connect(func(_i: int) -> void: _load_pose())
	right.add_child(pose_list)
	_heading(right, "Timeline")
	var tl_row := HBoxContainer.new()
	_button(tl_row, "Play/Pause", func() -> void: playing = not playing)
	_button(tl_row, "Key pose", _key_pose)
	_button(tl_row, "Key camera", _key_camera)
	right.add_child(tl_row)
	time_slider = HSlider.new()
	time_slider.min_value = 0.0
	time_slider.max_value = timeline.duration
	time_slider.step = 0.01
	time_slider.value_changed.connect(func(v: float) -> void:
		playhead = v
		_apply_timeline())
	right.add_child(time_slider)
	time_label = Label.new()
	right.add_child(time_label)
	_heading(right, "Keys")
	var keys := Label.new()
	keys.text = "Space play/pause · Z undo · Y redo\nR reset pose · F frame camera\nDrag marker: rotate joint\nRight-drag: orbit · Wheel: zoom"
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(keys)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status_label)

func _panel(parent: Control, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	parent.add_child(panel)
	return box

func _heading(parent: Control, text: String) -> void:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", 16)
	parent.add_child(lab)

func _button(parent: Control, text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func _set_status(text: String) -> void:
	if status_label:
		status_label.text = text

# ---------------------------------------------------------------- state

func _select_joint(name: String) -> void:
	selected_joint = name
	mannequin.set_selected(name)
	var idx := MannequinScript.JOINTS.find(name)
	var sel := joint_list.get_selected_items()
	if idx >= 0 and (sel.is_empty() or sel[0] != idx):
		joint_list.select(idx)
	_refresh_sliders()

func _refresh_sliders() -> void:
	var e := pose.get_rotation(selected_joint)
	var vals := [e.x, e.y, e.z]
	for axis in 3:
		(sliders[axis] as HSlider).set_value_no_signal(vals[axis])
		(sliders[axis] as HSlider).editable = not pose.is_locked(selected_joint)
		(slider_labels[axis] as Label).text = "%.0f" % vals[axis]
	lock_check.set_pressed_no_signal(pose.is_locked(selected_joint))

func _refresh_pose_list() -> void:
	pose_list.clear()
	for e in catalogue.list_kind("pose"):
		pose_list.add_item(("★ " if e["favorite"] else "") + String(e["name"]))

func _refresh_all() -> void:
	mannequin.apply_pose(pose)
	mannequin.set_markers_visible(settings.show_markers)
	_select_joint(selected_joint)
	_refresh_pose_list()
	_update_time_label()

func _push_undo() -> void:
	undo_stack.push(pose.snapshot())

func _do_undo() -> void:
	var prev: Variant = undo_stack.undo(pose.snapshot())
	if prev != null:
		pose.restore(prev)
		mannequin.apply_pose(pose)
		_refresh_sliders()

func _do_redo() -> void:
	var next: Variant = undo_stack.redo(pose.snapshot())
	if next != null:
		pose.restore(next)
		mannequin.apply_pose(pose)
		_refresh_sliders()

func _on_slider_changed(value: float, axis: int) -> void:
	var e := pose.get_rotation(selected_joint)
	match axis:
		0: e.x = value
		1: e.y = value
		2: e.z = value
	if pose.set_rotation(selected_joint, e):
		mannequin.apply_pose(pose)
		(slider_labels[axis] as Label).text = "%.0f" % value

func _save_pose() -> void:
	var name := pose_name_edit.text.strip_edges()
	if name == "":
		name = "pose-%d" % (catalogue.list_kind("pose").size() + 1)
	catalogue.put("pose", name, pose.to_dict())
	_refresh_pose_list()
	_set_status("Saved pose '%s'." % name)

func _selected_pose_name() -> String:
	var sel := pose_list.get_selected_items()
	if sel.is_empty():
		return ""
	return pose_list.get_item_text(sel[0]).trim_prefix("★ ")

func _load_pose() -> void:
	var name := _selected_pose_name()
	if name == "":
		_set_status("Select a saved pose first.")
		return
	var entry := catalogue.get_entry("pose", name)
	if entry.is_empty():
		return
	_push_undo()
	pose.from_dict(entry["payload"])
	mannequin.apply_pose(pose)
	_refresh_sliders()
	_set_status("Loaded pose '%s'." % name)

func _delete_pose() -> void:
	var name := _selected_pose_name()
	if name != "" and catalogue.remove("pose", name):
		_refresh_pose_list()
		_set_status("Deleted pose '%s'." % name)

func _key_pose() -> void:
	var track := timeline.ensure_track("Pose", "pose")
	timeline.set_key(track, playhead, pose.to_dict())
	_set_status("Pose keyed at %.2fs." % playhead)

func _key_camera() -> void:
	var track := timeline.ensure_track("Camera", "camera")
	timeline.set_key(track, playhead, {
		"yaw": cam_yaw, "pitch": cam_pitch, "distance": cam_distance,
		"target": [cam_target.x, cam_target.y, cam_target.z]})
	_set_status("Camera keyed at %.2fs." % playhead)

func _apply_timeline() -> void:
	var pose_track := timeline.find_track("Pose")
	if pose_track >= 0:
		var sampled: Variant = timeline.sample(pose_track, playhead)
		if sampled is Dictionary:
			pose.from_dict(sampled)
			mannequin.apply_pose(pose)
			_refresh_sliders()
	var cam_track := timeline.find_track("Camera")
	if cam_track >= 0:
		var cam: Variant = timeline.sample(cam_track, playhead)
		if cam is Dictionary:
			cam_yaw = float(cam["yaw"])
			cam_pitch = float(cam["pitch"])
			cam_distance = float(cam["distance"])
			_update_camera()
	var prop_track := timeline.find_track("Spring amount")
	if prop_track >= 0:
		var amount: Variant = timeline.sample(prop_track, playhead)
		if amount != null:
			spring.amount = float(amount)
	_update_time_label()

func _update_time_label() -> void:
	if time_label:
		time_label.text = "t = %.2f / %.2f s%s" % [
			playhead, timeline.duration, " (loop)" if timeline.loop else ""]

# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_distance = clampf(cam_distance * 0.9, 1.2, 8.0)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_distance = clampf(cam_distance * 1.1, 1.2, 8.0)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var picked := mannequin.pick_joint(camera, mb.position)
				if picked != "":
					_select_joint(picked)
					_dragging_joint = true
					_drag_moved = false
			else:
				_dragging_joint = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _orbiting:
			cam_yaw -= mm.relative.x * settings.orbit_sensitivity
			cam_pitch = clampf(cam_pitch - mm.relative.y * settings.orbit_sensitivity,
				-80.0, 80.0)
			_update_camera()
		elif _dragging_joint:
			if not _drag_moved:
				_push_undo()
				_drag_moved = true
			# Horizontal drag rotates around Z, vertical around X.
			# Same PoseModel state the sliders edit; sliders refresh after.
			var delta := Vector3(
				mm.relative.y * settings.drag_sensitivity, 0,
				-mm.relative.x * settings.drag_sensitivity)
			if pose.rotate_by(selected_joint, delta):
				mannequin.apply_pose(pose)
				_refresh_sliders()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if settings.is_action_event(k, "play_pause"):
			playing = not playing
		elif settings.is_action_event(k, "undo") and k.ctrl_pressed:
			_do_undo()
		elif settings.is_action_event(k, "redo") and k.ctrl_pressed:
			_do_redo()
		elif settings.is_action_event(k, "reset_pose"):
			_push_undo()
			pose.reset()
			_refresh_all()
		elif settings.is_action_event(k, "frame_camera"):
			cam_yaw = 25.0
			cam_pitch = -12.0
			cam_distance = 3.4
			_update_camera()

func _process(delta: float) -> void:
	if playing:
		playhead = timeline.normalize_time(playhead + delta)
		time_slider.set_value_no_signal(playhead)
		_apply_timeline()
	spring.step(_spring_anchor(), delta)
	for i in spring_dots.size():
		(spring_dots[i] as MeshInstance3D).position = spring.points[i]
