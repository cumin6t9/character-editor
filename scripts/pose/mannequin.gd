class_name Mannequin
extends Node3D
## Procedural capsule mannequin built entirely in code: no mesh assets,
## no provenance questions. Joint hierarchy of Node3D pivots; each pivot
## carries a capsule segment and a pickable marker sphere.
## Proportions are invented round numbers for a neutral figure.

const JOINTS := [
	"hips", "spine", "chest", "neck", "head",
	"shoulder_l", "elbow_l", "wrist_l",
	"shoulder_r", "elbow_r", "wrist_r",
	"hip_l", "knee_l", "ankle_l",
	"hip_r", "knee_r", "ankle_r",
]

# joint -> [parent, offset from parent pivot, segment length, radius]
const LAYOUT := {
	"hips": ["", Vector3(0, 0.98, 0), 0.16, 0.14],
	"spine": ["hips", Vector3(0, 0.16, 0), 0.20, 0.12],
	"chest": ["spine", Vector3(0, 0.22, 0), 0.22, 0.14],
	"neck": ["chest", Vector3(0, 0.26, 0), 0.10, 0.06],
	"head": ["neck", Vector3(0, 0.12, 0), 0.24, 0.11],
	"shoulder_l": ["chest", Vector3(0.22, 0.20, 0), 0.28, 0.055],
	"elbow_l": ["shoulder_l", Vector3(0, -0.28, 0), 0.26, 0.045],
	"wrist_l": ["elbow_l", Vector3(0, -0.26, 0), 0.16, 0.04],
	"shoulder_r": ["chest", Vector3(-0.22, 0.20, 0), 0.28, 0.055],
	"elbow_r": ["shoulder_r", Vector3(0, -0.28, 0), 0.26, 0.045],
	"wrist_r": ["elbow_r", Vector3(0, -0.26, 0), 0.16, 0.04],
	"hip_l": ["hips", Vector3(0.11, -0.04, 0), 0.42, 0.075],
	"knee_l": ["hip_l", Vector3(0, -0.42, 0), 0.42, 0.055],
	"ankle_l": ["knee_l", Vector3(0, -0.42, 0), 0.14, 0.04],
	"hip_r": ["hips", Vector3(-0.11, -0.04, 0), 0.42, 0.075],
	"knee_r": ["hip_r", Vector3(0, -0.42, 0), 0.42, 0.055],
	"ankle_r": ["knee_r", Vector3(0, -0.42, 0), 0.14, 0.04],
}

var pivots: Dictionary = {}  # name -> Node3D
var markers: Dictionary = {}  # name -> MeshInstance3D
var _body_mat: StandardMaterial3D
var _marker_mat: StandardMaterial3D
var _selected_mat: StandardMaterial3D
var selected: String = ""

func _ready() -> void:
	build()

func build() -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.72, 0.75, 0.80)
	_body_mat.roughness = 0.65
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.albedo_color = Color(0.25, 0.65, 0.95)
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selected_mat = StandardMaterial3D.new()
	_selected_mat.albedo_color = Color(0.98, 0.55, 0.20)
	_selected_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for name in JOINTS:
		var spec: Array = LAYOUT[name]
		var pivot := Node3D.new()
		pivot.name = name
		pivot.position = spec[1]
		var parent_name: String = spec[0]
		if parent_name == "":
			add_child(pivot)
		else:
			(pivots[parent_name] as Node3D).add_child(pivot)
		pivots[name] = pivot
		_add_segment(pivot, name, float(spec[2]), float(spec[3]))
		_add_marker(pivot, name)

func _add_segment(pivot: Node3D, name: String, length: float, radius: float) -> void:
	var mi := MeshInstance3D.new()
	if name == "head":
		var sphere := SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 2.0
		mi.mesh = sphere
		mi.position = Vector3(0, length * 0.55, 0)
	elif name in ["hips", "spine", "chest"]:
		var capsule := CapsuleMesh.new()
		capsule.radius = radius
		capsule.height = length + radius * 1.2
		mi.mesh = capsule
		mi.position = Vector3(0, length * 0.5, 0)
		mi.scale = Vector3(1.25, 1.0, 0.8)
	else:
		var capsule := CapsuleMesh.new()
		capsule.radius = radius
		capsule.height = length + radius
		mi.mesh = capsule
		mi.position = Vector3(0, -length * 0.5, 0)
	mi.material_override = _body_mat
	pivot.add_child(mi)

func _add_marker(pivot: Node3D, name: String) -> void:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.035
	sphere.height = 0.07
	mi.mesh = sphere
	mi.material_override = _marker_mat
	mi.set_meta("joint", name)
	pivot.add_child(mi)
	markers[name] = mi

func apply_pose(pose: PoseModel) -> void:
	for name in JOINTS:
		var pivot: Node3D = pivots[name]
		var e := pose.get_rotation(name)
		pivot.rotation_degrees = e
	(pivots["hips"] as Node3D).position = LAYOUT["hips"][1] + pose.root_offset

func set_selected(name: String) -> void:
	selected = name
	for n in markers:
		(markers[n] as MeshInstance3D).material_override = \
			_selected_mat if n == name else _marker_mat

func set_markers_visible(v: bool) -> void:
	for n in markers:
		(markers[n] as MeshInstance3D).visible = v

func joint_world_position(name: String) -> Vector3:
	return (pivots[name] as Node3D).global_position

## Nearest joint marker within max_px of a screen point, or "".
func pick_joint(camera: Camera3D, screen_pos: Vector2, max_px: float = 28.0) -> String:
	var best := ""
	var best_dist := max_px
	for name in JOINTS:
		var world := joint_world_position(name)
		if camera.is_position_behind(world):
			continue
		var dist := camera.unproject_position(world).distance_to(screen_pos)
		if dist < best_dist:
			best_dist = dist
			best = name
	return best
