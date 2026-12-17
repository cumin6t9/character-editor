class_name CatalogueStore
extends RefCounted
## Named-entry catalogue with tags, favourites and a recent list, persisted
## as one JSON file. Entries hold arbitrary JSON-safe payloads (poses,
## timelines, presets). Kinds are free-form strings chosen by the caller.

var _entries: Dictionary = {}  # "kind/name" -> {kind,name,payload,tags,favorite,updated}
var _recent: Array = []  # keys, most recent first
var _path: String = ""
const RECENT_CAP := 20

func _init(path: String = "") -> void:
	_path = path
	if path != "":
		reload()

static func key_of(kind: String, name: String) -> String:
	return kind + "/" + name

func put(kind: String, name: String, payload: Variant, tags: Array = []) -> void:
	var key := key_of(kind, name)
	var prev: Dictionary = _entries.get(key, {})
	_entries[key] = {
		"kind": kind,
		"name": name,
		"payload": payload,
		"tags": tags.duplicate(),
		"favorite": bool(prev.get("favorite", false)),
		"updated": Time.get_unix_time_from_system(),
	}
	_touch(key)
	persist()

func get_entry(kind: String, name: String) -> Dictionary:
	var key := key_of(kind, name)
	if not _entries.has(key):
		return {}
	_touch(key)
	return (_entries[key] as Dictionary).duplicate(true)

func has(kind: String, name: String) -> bool:
	return _entries.has(key_of(kind, name))

func remove(kind: String, name: String) -> bool:
	var key := key_of(kind, name)
	_recent.erase(key)
	var existed := _entries.erase(key)
	if existed:
		persist()
	return existed

func set_favorite(kind: String, name: String, fav: bool) -> void:
	var key := key_of(kind, name)
	if _entries.has(key):
		_entries[key]["favorite"] = fav
		persist()

func list_kind(kind: String, tag: String = "", favorites_only: bool = false) -> Array:
	var out: Array = []
	for key in _entries:
		var e: Dictionary = _entries[key]
		if e["kind"] != kind:
			continue
		if favorites_only and not e["favorite"]:
			continue
		if tag != "" and not (e["tags"] as Array).has(tag):
			continue
		out.append(e.duplicate(true))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["favorite"] != b["favorite"]:
			return a["favorite"]
		return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
	return out

func recent() -> Array:
	var out: Array = []
	for key in _recent:
		if _entries.has(key):
			out.append((_entries[key] as Dictionary).duplicate(true))
	return out

func count() -> int:
	return _entries.size()

func _touch(key: String) -> void:
	_recent.erase(key)
	_recent.push_front(key)
	if _recent.size() > RECENT_CAP:
		_recent.resize(RECENT_CAP)

func persist() -> Error:
	if _path == "":
		return OK
	return SaveUtil.save_json(_path, {"entries": _entries, "recent": _recent})

func reload() -> void:
	var data: Variant = SaveUtil.load_json(_path, {})
	if data is Dictionary:
		_entries = (data as Dictionary).get("entries", {})
		_recent = (data as Dictionary).get("recent", [])
