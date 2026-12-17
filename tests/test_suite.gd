extends Node
## Headless test suite for the model modules. Run:
##   godot --headless --path . --import
##   godot --headless --path . scenes/test_suite.tscn
## Exits 0 when all checks pass, 1 otherwise.

var passed := 0
var failed := 0

func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", label)

func check_approx(a: float, b: float, label: String, eps: float = 0.001) -> void:
	check(absf(a - b) <= eps, "%s (got %f, want %f)" % [label, a, b])

func _ready() -> void:
	_test_save_util()
	_test_undo()
	_test_catalogue()
	_test_settings()
	_test_pose()
	_test_timeline()
	_test_spring()
	_test_mannequin()
	print("TEST SUITE: %d passed, %d failed" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _test_save_util() -> void:
	var path := "user://test_save.json"
	check(SaveUtil.save_json(path, {"a": 1, "b": [1, 2]}) == OK, "save_json ok")
	var loaded: Variant = SaveUtil.load_json(path, {})
	check(loaded is Dictionary and int(loaded["a"]) == 1, "load_json roundtrip")
	check(SaveUtil.load_json("user://missing.json", "fb") == "fb", "load_json fallback")
	check(not FileAccess.file_exists(path + ".tmp"), "no temp file left")

func _test_undo() -> void:
	var u := UndoStack.new()
	check(not u.can_undo(), "undo empty")
	u.push({"v": 1})
	u.push({"v": 2})
	var prev: Variant = u.undo({"v": 3})
	check(prev != null and int(prev["v"]) == 2, "undo returns previous")
	check(u.can_redo(), "redo available")
	var next: Variant = u.redo(prev)
	check(next != null and int(next["v"]) == 3, "redo returns future")
	u.push({"v": 9})
	check(not u.can_redo(), "push clears redo")
	u.cap = 3
	for i in 5:
		u.push({"v": i})
	check(u.depth() == 3, "undo cap enforced")

func _test_catalogue() -> void:
	var path := "user://test_catalogue.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var c := CatalogueStore.new(path)
	c.put("pose", "wave", {"joints": {}}, ["greeting"])
	c.put("pose", "bow", {"joints": {}})
	c.put("timeline", "intro", {"duration": 2.0})
	check(c.count() == 3, "catalogue count")
	check(c.has("pose", "wave"), "catalogue has")
	check(c.list_kind("pose").size() == 2, "list_kind filters")
	check(c.list_kind("pose", "greeting").size() == 1, "tag filter")
	c.set_favorite("pose", "bow", true)
	check(c.list_kind("pose")[0]["name"] == "bow", "favourites sort first")
	check(c.list_kind("pose", "", true).size() == 1, "favourites only")
	var entry := c.get_entry("pose", "wave")
	check(not entry.is_empty() and entry["payload"] is Dictionary, "get_entry payload")
	check(c.recent()[0]["name"] == "wave", "recent tracks access")
	var reloaded := CatalogueStore.new(path)
	check(reloaded.count() == 3, "catalogue persists")
	check(c.remove("pose", "wave"), "remove existing")
	check(not c.remove("pose", "wave"), "remove missing is false")
	check(c.get_entry("pose", "wave").is_empty(), "removed entry gone")

func _test_settings() -> void:
	var s := AppSettings.new("user://test_settings.json")
	check(s.key_for("undo") == KEY_Z, "default bind")
	s.set_bind("undo", KEY_U)
	check(s.key_for("undo") == KEY_U, "rebind")
	var s2 := AppSettings.new("user://test_settings.json")
	check(s2.key_for("undo") == KEY_U, "bind persists")
	s2.set_bind("undo", KEY_Z)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	check(s.is_action_event(ev, "play_pause"), "action event matches")
	check(not s.is_action_event(ev, "undo"), "action event mismatch")

func _test_pose() -> void:
	var p := PoseModel.new(Mannequin.JOINTS)
	check(p.is_rest(), "pose starts at rest")
	check(p.set_rotation("head", Vector3(10, 20, 0)), "set rotation")
	check(p.get_rotation("head") == Vector3(10, 20, 0), "get rotation")
	check(p.rotate_by("head", Vector3(5, 0, 0)), "rotate_by")
	check(p.get_rotation("head").x == 15.0, "rotate_by accumulates")
	p.set_locked("head", true)
	check(not p.set_rotation("head", Vector3.ZERO), "locked joint rejects edit")
	p.reset()
	check(p.get_rotation("head").x == 15.0, "reset respects locks")
	p.set_locked("head", false)
	p.reset()
	check(p.is_rest(), "reset clears unlocked")
	check(not p.set_rotation("nope", Vector3.ZERO), "unknown joint rejected")
	p.set_rotation("chest", Vector3(0, 30, 0))
	var snap := p.snapshot()
	var q := PoseModel.new(Mannequin.JOINTS)
	q.restore(snap)
	check(q.get_rotation("chest").y == 30.0, "snapshot/restore")
	var a := PoseModel.new(Mannequin.JOINTS)
	var b := PoseModel.new(Mannequin.JOINTS)
	b.set_rotation("chest", Vector3(0, 60, 0))
	var mid := PoseModel.blend(a.to_dict(), b.to_dict(), 0.5)
	var m := PoseModel.new()
	m.from_dict(mid)
	check_approx(m.get_rotation("chest").y, 30.0, "pose blend midpoint")
	# JSON roundtrip (catalogue payloads go through JSON).
	var json_round: Variant = JSON.parse_string(JSON.stringify(p.to_dict()))
	var r := PoseModel.new(Mannequin.JOINTS)
	r.from_dict(json_round)
	check(r.get_rotation("chest").y == 30.0, "pose JSON roundtrip")

func _test_timeline() -> void:
	var t := TimelineModel.new()
	t.duration = 2.0
	var prop := t.add_track("amount", "property")
	t.set_key(prop, 0.0, 0.0)
	t.set_key(prop, 2.0, 10.0)
	check_approx(float(t.sample(prop, 1.0)), 5.0, "property lerp")
	check_approx(float(t.sample(prop, 0.0)), 0.0, "sample at first key")
	t.set_key(prop, 1.0, 4.0)
	check(t.key_count(prop) == 3, "key insert")
	t.set_key(prop, 1.0, 6.0)
	check(t.key_count(prop) == 3, "key replace same time")
	check_approx(float(t.sample(prop, 1.0)), 6.0, "replaced key value")
	check(t.remove_key(prop, 1.0), "remove key")
	check(not t.remove_key(prop, 1.0), "remove missing key")
	t.loop = true
	check_approx(t.normalize_time(2.5), 0.5, "loop wraps")
	t.loop = false
	check_approx(t.normalize_time(2.5), 2.0, "no-loop clamps")
	var empty := t.add_track("empty", "property")
	check(t.sample(empty, 0.0) == null, "empty track samples null")
	var pose_track := t.add_track("Pose", "pose")
	var a := PoseModel.new(Mannequin.JOINTS)
	var b := PoseModel.new(Mannequin.JOINTS)
	b.set_rotation("head", Vector3(0, 90, 0))
	t.set_key(pose_track, 0.0, a.to_dict())
	t.set_key(pose_track, 2.0, b.to_dict())
	t.loop = false
	var sampled: Variant = t.sample(pose_track, 1.0)
	var m := PoseModel.new()
	m.from_dict(sampled)
	check_approx(m.get_rotation("head").y, 45.0, "pose track blends")
	var cam := t.add_track("Camera", "camera")
	t.set_key(cam, 0.0, {"yaw": 0.0, "pitch": 0.0, "distance": 4.0, "target": [0, 1, 0]})
	t.set_key(cam, 2.0, {"yaw": 90.0, "pitch": -10.0, "distance": 2.0, "target": [0, 1, 0]})
	var cs: Variant = t.sample(cam, 1.0)
	check_approx(float(cs["yaw"]), 45.0, "camera track lerps yaw")
	check_approx(float(cs["distance"]), 3.0, "camera track lerps distance")
	var restored := TimelineModel.new()
	restored.from_dict(JSON.parse_string(JSON.stringify(t.to_dict())))
	check(restored.tracks.size() == t.tracks.size(), "timeline JSON roundtrip")
	check(restored.find_track("Pose") == pose_track, "find_track after restore")

func _test_spring() -> void:
	var chain := SpringChain.new(8, 0.1)
	chain.reset(Vector3(0, 1.5, 0))
	check(chain.point_count() == 8, "spring point count")
	check_approx(chain.tip().y, 1.5 - 0.7, "spring rest tip", 0.01)
	# Move the anchor sideways; chain should follow and stay finite,
	# with segment lengths preserved.
	for i in 120:
		var anchor := Vector3(sin(i * 0.1) * 0.4, 1.5, 0)
		chain.step(anchor, 1.0 / 60.0)
	check(chain.is_finite(), "spring stays finite")
	var lengths_ok := true
	for i in range(1, chain.point_count()):
		var d: float = (chain.points[i] as Vector3).distance_to(chain.points[i - 1])
		if absf(d - 0.1) > 0.01:
			lengths_ok = false
	check(lengths_ok, "spring segment lengths preserved")
	check(chain.points[0] == Vector3(sin(119 * 0.1) * 0.4, 1.5, 0),
		"spring root pinned to anchor")
	# Settles near rest when the anchor stops.
	for i in 300:
		chain.step(Vector3(0, 1.5, 0), 1.0 / 60.0)
	check(chain.tip().distance_to(Vector3(0, 0.8, 0)) < 0.15,
		"spring settles near rest")

func _test_mannequin() -> void:
	var mannequin := Mannequin.new()
	add_child(mannequin)
	check(mannequin.pivots.size() == Mannequin.JOINTS.size(), "all pivots built")
	check(mannequin.markers.size() == Mannequin.JOINTS.size(), "all markers built")
	var pose := PoseModel.new(Mannequin.JOINTS)
	var head_before := mannequin.joint_world_position("head")
	pose.set_rotation("chest", Vector3(45, 0, 0))
	mannequin.apply_pose(pose)
	check(mannequin.joint_world_position("head").distance_to(head_before) > 0.05,
		"pose moves head")
	mannequin.set_selected("head")
	check(mannequin.selected == "head", "selection tracked")
	mannequin.queue_free()
