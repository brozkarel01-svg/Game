extends SceneTree

const Backup = preload("res://scripts/colony_backup.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func encode(data: Dictionary) -> String:
	return JSON.stringify(data, "", true, true)

func check_branch_fixtures() -> void:
	for name in ["claude_v20", "playtest_v22"]:
		var payload := FileAccess.get_file_as_string("res://tests/fixtures/branch_saves/%s.json" % name)
		var source: Dictionary = JSON.parse_string(payload)
		var result := Backup.decode(payload)
		check(result.ok, "Original branch fixture failed import: " + name)
		if not result.ok:
			continue
		var candidate: Colony = result.candidate
		var restored: Dictionary = JSON.parse_string(encode(candidate.snapshot(false)))
		check(candidate.elapsed == source.elapsed and candidate.workers == source.workers, "Branch import changed time or population: " + name)
		if name == "claude_v20":
			check(candidate.encounter_seed == 4242 and candidate.encounter_from == 30 and candidate.enemy_health == 7.0, "Claude encounter state was replaced during migration")
			check(candidate.agents.filter(func(a): return a.cargo_kind == "care").size() == 6, "Claude migration lost travelling plant carers")
			check(restored.agents == source.agents, "Claude migration changed saved agents")
		else:
			check(candidate.surface_site_at(Colony.RAIN_SEED_SITE_ID).remaining == 9.0, "Playtest migration lost active rain seeds")
			var hollows := candidate.rooms.filter(func(room): return room.kind == Colony.ROOT_HOLLOW)
			check(hollows.size() == 1 and hollows[0].progress == 0.25, "Playtest migration lost root hollow construction")
			check(restored.rooms == source.rooms and restored.agents == source.agents, "Playtest migration changed rooms or agents")
		var migrated := Backup.decode(Backup.encode(candidate, true, 12345.0))
		check(migrated.ok, "Migrated branch fixture could not be exported and restored: " + name)
		if migrated.ok:
			var expected := candidate.snapshot(false)
			expected.saved_at = 12345.0
			expected.saved_paused = true
			check(encode(migrated.candidate.snapshot(false)) == encode(expected), "Current-format roundtrip changed migrated branch state: " + name)

func _initialize() -> void:
	check_branch_fixtures()
	var original := Colony.new()
	original.chamber_ready = true
	original.founding_progress = 1.0
	original.founding_elapsed = Colony.FOUNDING_DURATION
	original.elapsed = 50.0
	original.workers = 3
	original.sync_agents()
	original.food = 15.5
	original.set_surface_priority(0, 0)
	original.set_surface_priority(5, 2)
	check(original.plan_room("PANTRY_ROOM", 0), "Could not plan backup fixture room")
	original.room_at(0).progress = 1.0
	original.set_assignment_mode(true)
	check(original.assign_agent_to_room(1, 0), "Could not reserve backup fixture worker")
	check(original.save_game() == OK, "Could not write unchanged-save sentinel")
	var saved := FileAccess.get_file_as_string(Colony.SAVE_PATH)
	var before := original.snapshot(false)
	var payload := Backup.encode(original, true, 12345.0)
	check(original.snapshot(false) == before, "Export mutated the live colony")
	var result := Backup.decode(payload)
	check(result.ok, "Current backup failed validation")
	if result.ok:
		var expected := original.snapshot(false)
		expected.saved_at = 12345.0
		expected.saved_paused = true
		check(encode(result.candidate.snapshot(false)) == encode(expected), "Roundtrip lost colony state, reservations or priorities")
		check(result.candidate != original, "Import reused live instance")
	var legacy: Dictionary = JSON.parse_string(payload)
	legacy.version = 17
	for site in legacy.surface_sites:
		site.erase("priority")
	result = Backup.decode(encode(legacy))
	check(result.ok, "Version 17 backup failed migration")
	if result.ok:
		check(result.candidate.surface_sites.all(func(site): return site.priority == 1), "Old sources did not migrate to Normal")
	for version in range(1, Colony.SAVE_VERSION + 1):
		var old := Colony.new().snapshot(false)
		old.version = version
		check(Backup.decode(encode(old)).ok, "Supported save version failed: " + str(version))
	for invalid in ["", "not json", "[]", "null", "{\"version\":18}"]:
		result = Backup.decode(invalid)
		check(not result.ok and result.error == "BACKUP_INVALID", "Malformed JSON accepted")
	var future := original.snapshot(false)
	future.version = Colony.SAVE_VERSION + 1
	result = Backup.decode(encode(future))
	check(not result.ok and result.error == "BACKUP_UNSUPPORTED", "Future format was not identified")
	result = Backup.decode("ě".repeat(Backup.MAX_BYTES / 2 + 1))
	check(not result.ok and result.error == "BACKUP_TOO_LARGE", "Size limit ignored UTF-8 bytes")
	check(Colony.write_snapshot_file("user://backup.json", payload) == OK, "Could not create backup file")
	check(Backup.read_file("user://backup.json").ok, "Backup file read failed")
	result = Backup.read_file("user://missing-backup.json")
	check(not result.ok and result.error == "BACKUP_IO_ERROR", "Missing file did not report IO failure")
	check(FileAccess.get_file_as_string(Colony.SAVE_PATH) == saved and original.snapshot(false) == before, "Preparing import overwrote current colony")
	for name in DirAccess.get_files_at("user://"):
		check(not name.begins_with("colony_backup_validate_"), "Temporary validation file leaked")
	var menu := ColonyBackupMenu.new()
	check(menu.format_backup_date(1700000000.0) == "2023-11-14 22:13:20 UTC", "Valid backup date formatted incorrectly")
	for timestamp in [0.0, -1.0, 1e300, INF, NAN]:
		check(menu.format_backup_date(timestamp) == tr("BACKUP_OLD_DATE"), "Unrepresentable backup date overflowed")
	menu.free()
	if failures == 0:
		print("PASS: portable backup roundtrip, original branch fixtures, old migrations, malformed/future/oversized files, unchanged live save and safe date display")
	quit(0 if failures == 0 else 1)
