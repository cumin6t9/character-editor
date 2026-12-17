class_name TimelineModel
extends RefCounted
## Deterministic timeline sequencer model: named tracks of keyframes.
## Track kinds: "property" (float), "pose" (pose snapshot Dictionary,
## blended), "camera" (orbit Dictionary {yaw,pitch,distance,target}).
## Sampling is a pure function of time; playback state lives in the UI.

var duration: float = 4.0  # seconds
var loop: bool = true
var tracks: Array = []  # {name, kind, keys: [{time, value}] sorted}

func add_track(name: String, kind: String) -> int:
	tracks.append({"name": name, "kind": kind, "keys": []})
	return tracks.size() - 1

func find_track(name: String) -> int:
	for i in tracks.size():
		if tracks[i]["name"] == name:
			return i
	return -1

func ensure_track(name: String, kind: String) -> int:
	var i := find_track(name)
	return i if i >= 0 else add_track(name, kind)

func remove_track(index: int) -> void:
	if index >= 0 and index < tracks.size():
		tracks.remove_at(index)

## Insert or replace the keyframe at (track, time). Times clamp to
## [0, duration]; keys stay sorted.
func set_key(track: int, time: float, value: Variant) -> void:
	if track < 0 or track >= tracks.size():
		return
	var t := clampf(time, 0.0, duration)
	var keys: Array = tracks[track]["keys"]
	for k in keys:
		if is_equal_approx(float(k["time"]), t):
			k["value"] = value
			return
	keys.append({"time": t, "value": value})
	keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"]))

func remove_key(track: int, time: float) -> bool:
	if track < 0 or track >= tracks.size():
		return false
	var keys: Array = tracks[track]["keys"]
	for i in keys.size():
		if is_equal_approx(float(keys[i]["time"]), time):
			keys.remove_at(i)
			return true
	return false

func key_count(track: int) -> int:
	return (tracks[track]["keys"] as Array).size() \
		if track >= 0 and track < tracks.size() else 0

## Wrap or clamp a playhead time according to the loop flag.
func normalize_time(time: float) -> float:
	if duration <= 0.0:
		return 0.0
	if loop:
		return fposmod(time, duration)
	return clampf(time, 0.0, duration)

## Sample one track at a time. Returns null for an empty track.
## Floats lerp, pose snapshots blend, camera dicts lerp component-wise,
## anything else steps to the most recent key.
func sample(track: int, time: float) -> Variant:
	if track < 0 or track >= tracks.size():
		return null
	var keys: Array = tracks[track]["keys"]
	if keys.is_empty():
		return null
	var t := normalize_time(time)
	if t <= float(keys[0]["time"]):
		return keys[0]["value"]
	if t >= float(keys[keys.size() - 1]["time"]):
		return keys[keys.size() - 1]["value"]
	for i in range(keys.size() - 1):
		var a: Dictionary = keys[i]
		var b: Dictionary = keys[i + 1]
		var ta := float(a["time"])
		var tb := float(b["time"])
		if t >= ta and t <= tb:
			var f := 0.0 if tb <= ta else (t - ta) / (tb - ta)
			return _blend_values(tracks[track]["kind"], a["value"], b["value"], f)
	return keys[keys.size() - 1]["value"]

func _blend_values(kind: String, a: Variant, b: Variant, f: float) -> Variant:
	match kind:
		"property":
			return lerpf(float(a), float(b), f)
		"pose":
			return PoseModel.blend(a, b, f)
		"camera":
			var out := {}
			for k in ["yaw", "pitch", "distance"]:
				out[k] = lerpf(float(a.get(k, 0.0)), float(b.get(k, 0.0)), f)
			var ta: Array = a.get("target", [0, 1, 0])
			var tb: Array = b.get("target", [0, 1, 0])
			out["target"] = [
				lerpf(float(ta[0]), float(tb[0]), f),
				lerpf(float(ta[1]), float(tb[1]), f),
				lerpf(float(ta[2]), float(tb[2]), f),
			]
			return out
		_:
			return a if f < 1.0 else b

func to_dict() -> Dictionary:
	return {"duration": duration, "loop": loop, "tracks": tracks.duplicate(true)}

func from_dict(d: Dictionary) -> void:
	duration = float(d.get("duration", 4.0))
	loop = bool(d.get("loop", true))
	tracks = (d.get("tracks", []) as Array).duplicate(true)
