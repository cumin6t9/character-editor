class_name AppSettings
extends RefCounted
## Editor settings + keybinds, persisted as JSON under user://.
## Keybinds map action name -> physical keycode; defaults are neutral.

const DEFAULT_BINDS := {
	"undo": KEY_Z,
	"redo": KEY_Y,
	"play_pause": KEY_SPACE,
	"reset_pose": KEY_R,
	"toggle_timeline": KEY_T,
	"frame_camera": KEY_F,
}

var binds: Dictionary = DEFAULT_BINDS.duplicate()
var orbit_sensitivity: float = 0.35
var drag_sensitivity: float = 0.6
var show_markers: bool = true
var spring_amount: float = 1.0
var _path: String = ""

func _init(path: String = "user://settings.json") -> void:
	_path = path
	reload()

func key_for(action: String) -> int:
	return int(binds.get(action, 0))

func set_bind(action: String, keycode: int) -> void:
	binds[action] = keycode
	persist()

func is_action_event(event: InputEventKey, action: String) -> bool:
	return event.pressed and not event.echo \
		and event.physical_keycode == key_for(action)

func to_dict() -> Dictionary:
	return {
		"binds": binds,
		"orbit_sensitivity": orbit_sensitivity,
		"drag_sensitivity": drag_sensitivity,
		"show_markers": show_markers,
		"spring_amount": spring_amount,
	}

func apply_dict(d: Dictionary) -> void:
	var b: Dictionary = d.get("binds", {})
	for action in DEFAULT_BINDS:
		if b.has(action):
			binds[action] = int(b[action])
	orbit_sensitivity = float(d.get("orbit_sensitivity", orbit_sensitivity))
	drag_sensitivity = float(d.get("drag_sensitivity", drag_sensitivity))
	show_markers = bool(d.get("show_markers", show_markers))
	spring_amount = float(d.get("spring_amount", spring_amount))

func persist() -> Error:
	return SaveUtil.save_json(_path, to_dict())

func reload() -> void:
	var data: Variant = SaveUtil.load_json(_path, {})
	if data is Dictionary:
		apply_dict(data)
