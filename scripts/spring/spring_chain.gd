class_name SpringChain
extends RefCounted
## Verlet spring chain for secondary motion (straps, tails, antennae,
## cloth strips). The root is pinned to an anchor each step; segments
## keep their rest length, gravity and damping are tunable, and a
## stiffness pull toward the rest direction keeps the chain from
## collapsing. Defaults are invented neutral values.

var points: Array = []  # Vector3, points[0] is the anchor
var _prev: Array = []
var segment_length: float = 0.09
var gravity: Vector3 = Vector3(0, -9.8, 0)
var damping: float = 0.92  # velocity retained per step at 60 Hz
var stiffness: float = 0.35  # pull toward rest pose, 0..1
var rest_direction: Vector3 = Vector3(0, -1, 0)
var amount: float = 1.0  # master secondary-motion amount

func _init(count: int = 8, seg_len: float = 0.09) -> void:
	segment_length = seg_len
	reset(Vector3.ZERO, count)

func reset(anchor: Vector3, count: int = -1) -> void:
	var n := count if count > 0 else maxi(points.size(), 2)
	points.clear()
	_prev.clear()
	for i in n:
		var p := anchor + rest_direction.normalized() * segment_length * i
		points.append(p)
		_prev.append(p)

func point_count() -> int:
	return points.size()

## Advance the simulation. anchor is the root's current world position;
## external_force is an optional impulse (wind, motion shake).
func step(anchor: Vector3, delta: float, external_force: Vector3 = Vector3.ZERO) -> void:
	if points.size() < 2 or delta <= 0.0:
		return
	var dt := minf(delta, 1.0 / 30.0)
	var damp := pow(damping, dt * 60.0)
	points[0] = anchor
	_prev[0] = anchor
	for i in range(1, points.size()):
		var p: Vector3 = points[i]
		var velocity: Vector3 = (p - _prev[i]) * damp * amount
		_prev[i] = p
		p += velocity + (gravity + external_force) * dt * dt
		# Stiffness: ease toward where the rest pose would put this point.
		var rest_pos: Vector3 = points[i - 1] \
			+ rest_direction.normalized() * segment_length
		p = p.lerp(rest_pos, clampf(stiffness * amount, 0.0, 1.0) * dt * 8.0)
		points[i] = p
	# Distance constraints, root to tip.
	for i in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var diff := b - a
		var dist := diff.length()
		if dist > 0.0001:
			points[i] = a + diff * (segment_length / dist)

func is_finite() -> bool:
	for p in points:
		if not (p as Vector3).is_finite():
			return false
	return true

func tip() -> Vector3:
	return points[points.size() - 1] if not points.is_empty() else Vector3.ZERO
