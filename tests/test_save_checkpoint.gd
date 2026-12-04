extends SceneTree
const Sim = preload("res://scripts/colony.gd")
const Checkpoint = preload("res://scripts/save_checkpoint.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func encode(data: Dictionary) -> String:
	return JSON.stringify(data, "", true, true)

func _initialize() -> void:
	var current = Sim.new()
	current.saved_at = 1000
	var before: Dictionary = current.snapshot()
	check(not Checkpoint.restore_text_if_newer(current, "not json"), "Invalid JSON restored")
	check(current.snapshot() == before, "Invalid JSON touched current state")
	var newer: Dictionary = current.snapshot()
	newer.saved_at = 1001
	newer.food = -100
	check(not Checkpoint.restore_text_if_newer(current, encode(newer)), "Invalid newer colony bypassed validation")
	check(current.snapshot() == before, "Rejected newer colony touched current state")
	newer = current.snapshot()
	newer.saved_at = 1001
	newer.saved_paused = true
	newer.food = 12.5
	check(Checkpoint.restore_text_if_newer(current, encode(newer)), "Valid newer checkpoint did not restore")
	check(current.saved_at == 1001 and current.saved_paused and current.food == 12.5, "Checkpoint state was not fully restored")
	var restored: Dictionary = current.snapshot()
	check(not Checkpoint.restore_text_if_newer(current, encode(before)), "Older checkpoint replaced newer file state")
	check(not Checkpoint.restore_text_if_newer(current, encode(restored)), "Equal timestamp replaced file state")
	check(current.snapshot() == restored, "Old/equal checkpoint touched current state")
	var missing_stamp := restored.duplicate(true)
	missing_stamp.erase("saved_at")
	missing_stamp.version = 6
	check(not Checkpoint.restore_text_if_newer(current, encode(missing_stamp)), "Unstamped legacy checkpoint invented a newer claim")
	# A valid checkpoint can recover a browser colony when the file save was
	# never flushed, while the fresh in-memory colony still has stamp zero.
	var absent = Sim.new()
	check(Checkpoint.restore_text_if_newer(absent, encode(restored)), "Checkpoint could not recover absent file state")
	check(absent.saved_at == current.saved_at and absent.food == current.food, "Recovered checkpoint differs")
	check(not FileAccess.file_exists(Checkpoint.RESTORE_PATH), "Temporary validation file was left behind")
	if not OS.has_feature("web"):
		before = current.snapshot()
		check(not Checkpoint.save(current) and not Checkpoint.restore_newer(current), "Native browser checkpoint was not a no-op")
		check(current.snapshot() == before, "Native no-op touched state")
	if failures == 0:
		print("PASS: validated newer browser checkpoint, no mutation on rejection/old/equal stamps, absent file recovery, unstamped legacy guard, native no-op")
	quit(0 if failures == 0 else 1)
