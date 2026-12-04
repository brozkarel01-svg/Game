class_name SaveCheckpoint
extends RefCounted

# The synchronous browser checkpoint complements Godot's asynchronous user://
# IndexedDB persistence when Safari suspends or closes a page immediately.
const RESTORE_PATH := "user://utr_checkpoint_restore.json"
static var _bridge: JavaScriptObject

static func _storage() -> JavaScriptObject:
	if not OS.has_feature("web"):
		return null
	if _bridge == null:
		# This is fixed source only. Snapshot data is passed as a method argument,
		# never interpolated into JavaScript source or evaluated as code.
		JavaScriptBridge.eval("""
(function () {
  window.utrCheckpoint = {
    store_snapshot: function (payload) {
      try { window.localStorage.setItem('utr-v01-checkpoint', payload); return true; }
      catch (_) { return false; }
    },
    read_snapshot: function () {
      try { return window.localStorage.getItem('utr-v01-checkpoint') || ''; }
      catch (_) { return ''; }
    }
  };
})();
""", true)
		_bridge = JavaScriptBridge.get_interface("utrCheckpoint")
	return _bridge

static func save(colony: Colony) -> bool:
	if not is_finite(colony.saved_at) or colony.saved_at <= 0:
		return false
	var storage := _storage()
	if storage == null:
		return false
	return bool(storage.store_snapshot(JSON.stringify(colony.snapshot(), "", true, true)))

static func restore_newer(colony: Colony) -> bool:
	var storage := _storage()
	if storage == null:
		return false
	var payload = storage.read_snapshot()
	if not payload is String or payload.is_empty():
		return false
	return restore_text_if_newer(colony, payload)

static func restore_text_if_newer(colony: Colony, payload: String) -> bool:
	# localStorage is untrusted input. Metadata only selects a candidate; the
	# complete save goes through Colony's normal validation before any restore.
	var parser := JSON.new()
	if parser.parse(payload) != OK:
		return false
	var metadata = parser.data
	if not metadata is Dictionary or not metadata.has("saved_at"):
		return false
	if not metadata.saved_at is float or not is_finite(metadata.saved_at) or metadata.saved_at <= maxf(0.0, colony.saved_at):
		return false
	var file := FileAccess.open(RESTORE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(payload)
	file.close()
	var candidate := Colony.new()
	var valid := candidate.load_game(RESTORE_PATH)
	if valid and candidate.saved_at > colony.saved_at:
		# Validate in a separate instance first so a rejected checkpoint cannot
		# partially overwrite the currently loaded colony.
		valid = colony.load_game(RESTORE_PATH)
	else:
		valid = false
	DirAccess.remove_absolute(RESTORE_PATH)
	return valid
