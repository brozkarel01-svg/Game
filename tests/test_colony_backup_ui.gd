extends SceneTree

class UnwritableColony extends Colony:
	func save_game(_path: String = SAVE_PATH) -> Error:
		return ERR_CANT_CREATE

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.colony.advance(90)
	check(scene.save_current() == OK, "Could not save backup UI fixture")
	var menu: ColonyBackupMenu = scene.backup_menu
	menu.open()
	check(menu.is_open() and not scene.map_input_allowed(), "Backup menu leaked map input")
	var original: Colony = scene.colony
	var before: Dictionary = original.snapshot(false)
	menu.receive_text("{invalid file}")
	check(menu.pending == null and not menu.confirmation.visible and scene.colony == original, "Invalid file offered replacement")
	var candidate := Colony.new()
	candidate.food = 9.5
	var payload := ColonyBackup.encode(candidate, false, 1000)
	menu.receive_text(payload)
	check(menu.confirmation.visible and menu.pending != null, "Import bypassed confirmation")
	scene._process(0.5)
	check(original.snapshot(false) == before, "Colony advanced during confirmation")
	menu.cancel_import()
	check(menu.pending == null and scene.colony == original and menu.dialog.visible, "Cancel replaced colony")
	menu.receive_text(payload)
	menu.confirm_import()
	check(scene.colony != original and scene.colony.food == 9.5 and scene.colony.elapsed == 0, "Confirmed import failed or granted offline progress")
	check(not scene.paused and scene.colony.saved_at > 1000 and scene.last_away_report.is_empty(), "Import did not restore pause/stamp safely")
	check(not menu.is_open() and scene.selected_room == "", "Import left modal or build state")
	var restored := Colony.new()
	check(restored.load_game() and restored.food == 9.5, "Imported colony was not persisted")
	var live: Colony = scene.colony
	check(scene.install_backup(UnwritableColony.new()) != OK and scene.colony == live, "Failed write replaced live colony")
	menu.dialog.hide()
	menu.receive_text(payload)
	check(not menu.confirmation.visible and menu.pending == null, "Dismissed menu accepted a late callback")
	menu.open()
	scene.enter_background()
	scene.colony.saved_at = Time.get_unix_time_from_system() - 120
	scene.leave_background()
	check(not scene._report_dialog.visible and menu.dialog.visible, "Background return collided with backup dialog")
	scene.free()
	await process_frame
	if failures == 0:
		print("PASS: backup modal, invalid/cancel/confirm import, no offline claim, failed-write preservation, late callback and background safety")
	quit(0 if failures == 0 else 1)

func _initialize() -> void:
	call_deferred("run")
