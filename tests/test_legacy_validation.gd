extends SceneTree

var failures := 0
var live: Colony
var baseline: Dictionary
var saved_baseline: String

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture() -> Dictionary:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_progress = 1.0
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.elapsed = 50.0
	colony.workers = 1
	colony.sync_agents()
	colony.brood = [{"id": 1, "caste": "worker", "stage": 0, "age": 0.0}]
	colony.next_brood_id = 2
	colony.plan_room("PANTRY_ROOM", 0)
	colony.saved_at = 101
	return colony.snapshot()

func reject(data: Dictionary, description: String) -> void:
	var payload := JSON.stringify(data, "", true, true)
	check(Colony.write_snapshot_file("user://invalid-legacy.json", payload) == OK, "Could not write malformed fixture")
	check(not live.load_game("user://invalid-legacy.json"), "Direct load accepted " + description)
	check(live.snapshot(false) == baseline, "Direct load changed live state")
	check(not SaveCheckpoint.restore_text_if_newer(live, payload), "Checkpoint accepted " + description)
	check(live.snapshot(false) == baseline, "Checkpoint changed live state")
	var result := ColonyBackup.decode(payload)
	check(not result.ok and result.error == "BACKUP_INVALID", "Backup accepted " + description)
	check(FileAccess.get_file_as_string(Colony.SAVE_PATH) == saved_baseline, "Validation replaced saved colony")
	check(not FileAccess.file_exists(SaveCheckpoint.RESTORE_PATH), "Rejected checkpoint leaked temporary data")

func _initialize() -> void:
	live = Colony.new()
	live.food = 12.5
	live.saved_at = 100
	check(live.save_game() == OK, "Could not save live-colony fixture")
	baseline = live.snapshot(false)
	saved_baseline = FileAccess.get_file_as_string(Colony.SAVE_PATH)
	var valid := fixture()
	for version in [true, false, "18", [], {}, null, 0, -1, 1.5]:
		var data := valid.duplicate(true)
		data.version = version
		reject(data, "invalid version " + str(version))
	for version in [9, 12, 13, 14]:
		for value in [true, false, [], {}, 1.5, null]:
			var data := valid.duplicate(true)
			data.version = version
			data.agents[0].cargo_kind = value
			reject(data, "cargo_kind")
			data = valid.duplicate(true)
			data.version = version
			data.rooms[0].kind = value
			reject(data, "room kind")
			if version >= 12:
				for target in ["agent", "brood", "selection"]:
					data = valid.duplicate(true)
					data.version = version
					if target == "agent":
						data.agents[0].caste = value
					elif target == "brood":
						data.brood[0].caste = value
					else:
						data.selected_brood_caste = value
					reject(data, "caste")
	for version in [3, 6, 7, 9, 11]:
		var data := valid.duplicate(true)
		data.version = version
		data.erase("selected_brood_caste")
		data.brood[0].erase("caste")
		data.agents[0].erase("caste")
		if version < 8:
			data.agents[0].erase("cargo_kind")
		check(ColonyBackup.decode(JSON.stringify(data, "", true, true)).ok, "Valid old migration no longer works")
	if failures == 0:
		print("PASS: malformed legacy names/types rejected by load/checkpoint/backup without mutation; valid old migrations retained")
	quit(0 if failures == 0 else 1)
