class_name PoseModel
extends RefCounted
## Joint-rotation pose state, skeleton-agnostic: joint name -> Euler
## rotation in degrees (Vector3). Locks pin a joint against edits.
## Serializes to a plain JSON-safe Dictionary.

var joints: Dictionary = {}  # name -> Vector3 (degrees)
var locks: Dictionary = {}  # name -> bool
var root_offset: Vector3 = Vector3.ZERO  # metres, applied to hips node

func _init(joint_names: Array = []) -> void:
	for n in joint_names:
		joints[n] = Vector3.ZERO
		locks[n] = false

func joint_names() -> Array:
	var names := joints.keys()
	names.sort()
	return names

func get_rotation(name: String) -> Vector3:
	return joints.get(name, Vector3.ZERO)

func is_locked(name: String) -> bool:
	return bool(locks.get(name, false))

func set_locked(name: String, locked: bool) -> void:
	if joints.has(name):
		locks[name] = locked

## Returns false when the joint is unknown or locked.
func set_rotation(name: String, euler_deg: Vector3) -> bool:
	if not joints.has(name) or is_locked(name):
		return false
	joints[name] = euler_deg
	return true

func rotate_by(name: String, delta_deg: Vector3) -> bool:
	return set_rotation(name, get_rotation(name) + delta_deg)

func reset() -> void:
	for n in joints:
		if not is_locked(n):
			joints[n] = Vector3.ZERO
	root_offset = Vector3.ZERO

func is_rest() -> bool:
	if root_offset != Vector3.ZERO:
		return false
	for n in joints:
		if joints[n] != Vector3.ZERO:
			return false
	return true

func snapshot() -> Dictionary:
	return to_dict()

func restore(d: Dictionary) -> void:
	from_dict(d)

func to_dict() -> Dictionary:
	var j: Dictionary = {}
	for n in joints:
		var v: Vector3 = joints[n]
		j[n] = [v.x, v.y, v.z]
	return {
		"joints": j,
		"locks": locks.duplicate(),
		"root_offset": [root_offset.x, root_offset.y, root_offset.z],
	}

func from_dict(d: Dictionary) -> void:
	var j: Dictionary = d.get("joints", {})
	for n in j:
		var a: Array = j[n]
		if a.size() == 3:
			joints[n] = Vector3(float(a[0]), float(a[1]), float(a[2]))
	var l: Dictionary = d.get("locks", {})
	for n in l:
		locks[n] = bool(l[n])
	var r: Array = d.get("root_offset", [0, 0, 0])
	if r.size() == 3:
		root_offset = Vector3(float(r[0]), float(r[1]), float(r[2]))

## Interpolated pose between two snapshots (for timeline pose tracks).
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var pa := PoseModel.new()
	pa.from_dict(a)
	var pb := PoseModel.new()
	pb.from_dict(b)
	var out := PoseModel.new()
	var names := {}
	for n in pa.joints:
		names[n] = true
	for n in pb.joints:
		names[n] = true
	for n in names:
		out.joints[n] = pa.get_rotation(n).lerp(pb.get_rotation(n), t)
		out.locks[n] = pa.is_locked(n)
	out.root_offset = pa.root_offset.lerp(pb.root_offset, t)
	return out.to_dict()
