class_name ColonyBackup
extends RefCounted



const MAX_BYTES: = 2 * 1024 * 1024
const MAX_VERSION: = Colony.SAVE_VERSION
static var _validation_serial: = 0

static func encode(colony: Colony, paused: bool, now: float) -> String:
	if not is_finite(now) or now < 0:
		return ""
	var data: = colony.snapshot(false)
	data.saved_at = now
	data.saved_paused = paused
	return JSON.stringify(data, "", true, true)

static func _failure(key: String) -> Dictionary:
	return {"ok": false, "error": key}

static func decode(payload: String) -> Dictionary:
	if payload.to_utf8_buffer().size() > MAX_BYTES:
		return _failure("BACKUP_TOO_LARGE")
	var parser: = JSON.new()
	if parser.parse(payload) != OK or not parser.data is Dictionary:
		return _failure("BACKUP_INVALID")
	var data: Dictionary = parser.data
	var version = data.get("version")
	if not version is float or not is_finite(version) or version != floor(version) or version < 1:
		return _failure("BACKUP_INVALID")
	if version > MAX_VERSION:
		return _failure("BACKUP_UNSUPPORTED")
	if not _safe_shape(data):
		return _failure("BACKUP_INVALID")


	_validation_serial += 1
	var path: = "user://colony_backup_validate_%d_%d.json" % [Time.get_ticks_usec(), _validation_serial]
	var file: = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _failure("BACKUP_IO_ERROR")
	file.store_string(payload)
	file.flush()
	var write_error: = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(path)
		return _failure("BACKUP_IO_ERROR")
	var candidate: = Colony.new()
	var valid: = candidate.load_game(path)
	DirAccess.remove_absolute(path)
	if not valid:
		return _failure("BACKUP_INVALID")
	return {"ok": true, "error": "", "candidate": candidate}

static func read_file(path: String) -> Dictionary:
	var file: = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _failure("BACKUP_IO_ERROR")
	if file.get_length() > MAX_BYTES:
		file.close()
		return _failure("BACKUP_TOO_LARGE")
	var bytes: = file.get_buffer(file.get_length())
	var read_error: = file.get_error()
	file.close()
	if read_error != OK:
		return _failure("BACKUP_IO_ERROR")
	var payload: = bytes.get_string_from_utf8()

	if payload.to_utf8_buffer() != bytes:
		return _failure("BACKUP_INVALID")
	return decode(payload)

static func _safe_shape(data: Dictionary) -> bool:


	var shape: = Colony.new().snapshot(false)
	for key in shape:
		if not data.has(key):
			continue
		if typeof(shape[key]) in [TYPE_INT, TYPE_FLOAT]:
			if not data[key] is float or not is_finite(data[key]):
				return false
		elif typeof(data[key]) != typeof(shape[key]):
			return false
	var limits: = {"brood": 150, "agents": 150, "rooms": 64, "connections": 2016, 
		"pending_carcasses": 1000, "resource_patches": 64, "surface_sites": Colony.DEFAULT_SURFACE_SITES.size()}
	for key in limits:
		if not data.has(key):
			continue
		if not data[key] is Array or data[key].size() > limits[key]:
			return false
		for item in data[key]:
			if not item is Dictionary:
				return false


	if data.version >= 2 and not data.get("rooms") is Array:
		return false
	for agent in data.get("agents", []):
		if not agent.get("phase") is String:
			return false


	for room in data.get("rooms", []):
		if not room.get("kind") is String or not room.get("slot") is float or not room.get("progress") is float:
			return false
		for key in ["slot", "parent", "progress", "x", "y"]:
			if room.has(key) and ( not room[key] is float or not is_finite(room[key])):
				return false
		for key in ["removing", "rock_cut"]:
			if room.has(key) and not room[key] is bool:
				return false
		if room.has("path") and not Colony._valid_path_points(room.path):
			return false
	for edge in data.get("connections", []):
		if edge.has("path") and not Colony._valid_path_points(edge.path):
			return false
	return true
