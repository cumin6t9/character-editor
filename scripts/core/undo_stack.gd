class_name UndoStack
extends RefCounted
## Bounded snapshot undo/redo. States are opaque Variants (Dictionaries in
## practice); the owner applies whatever undo()/redo() returns.

var _past: Array = []
var _future: Array = []
var cap: int = 100

func push(state: Variant) -> void:
	_past.append(state)
	if _past.size() > cap:
		_past.pop_front()
	_future.clear()

func can_undo() -> bool:
	return not _past.is_empty()

func can_redo() -> bool:
	return not _future.is_empty()

## Move current state to the redo stack, return the previous state (or null).
func undo(current: Variant) -> Variant:
	if _past.is_empty():
		return null
	_future.append(current)
	return _past.pop_back()

func redo(current: Variant) -> Variant:
	if _future.is_empty():
		return null
	_past.append(current)
	return _future.pop_back()

func clear() -> void:
	_past.clear()
	_future.clear()

func depth() -> int:
	return _past.size()
