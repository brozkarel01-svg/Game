extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var colony := Colony.new()
	var path := "user://atomic-save.json"
	var exported := "user://atomic-export.json"
	if args[0] == "prepare":
		var payload := JSON.stringify(colony.snapshot(), "", true, true)
		var ok := colony.save_game(path) == OK and Colony.write_snapshot_file(exported, payload) == OK
		var check := Colony.new()
		ok = ok and check.load_game(path) and FileAccess.get_file_as_string(exported) == payload
		print("PASS: ordinary save/export roundtrip" if ok else "FAIL: ordinary save/export")
		quit(0 if ok else 1)
		return
	if args[0] != "limited":
		quit(1)
		return
	var before := FileAccess.get_file_as_string(path)
	var export_before := FileAccess.get_file_as_string(exported)
	colony.food = 3.25
	var saved := colony.save_game(path)
	var result := Colony.write_snapshot_file(exported, JSON.stringify(colony.snapshot(), "", true, true))
	var preserved := FileAccess.get_file_as_string(path) == before and FileAccess.get_file_as_string(exported) == export_before
	var cleaned := not FileAccess.file_exists(path + ".tmp") and not FileAccess.file_exists(exported + ".tmp")
	var restored := Colony.new()
	var ok := saved != OK and result != OK and preserved and cleaned and restored.load_game(path) and restored.load_game(exported)
	print("PASS: real short writes rejected; previous save/export retained and temporary files removed" if ok else "FAIL: short write corrupted save/export")
	quit(0 if ok else 1)
