class_name BackupBrowser
extends RefCounted

signal selected(payload: String)
signal failed(key: String)
signal canceled

var _bridge: JavaScriptObject
var _callback: JavaScriptObject

func initialize() -> void :
	if not OS.has_feature("web") or _bridge != null:
		return


	var source: = FileAccess.get_file_as_string("res://web/colony_backup.js")
	if source.is_empty():
		return
	JavaScriptBridge.eval(source, true)
	_bridge = JavaScriptBridge.get_interface("utrBackupBridge")
	if _bridge != null:
		_callback = JavaScriptBridge.create_callback(_receive)
		_bridge.attach(_callback)

func dispose() -> void :
	if _bridge != null:
		_bridge.dispose()
	_bridge = null
	_callback = null

func download(payload: String, filename: String) -> bool:
	initialize()
	return _bridge != null and bool(_bridge.download(payload, filename))

func pick() -> void :
	initialize()
	if _bridge == null:
		failed.emit("BACKUP_IO_ERROR")
		return
	_bridge.pick()

func _receive(arguments: Array) -> void :
	if _bridge == null or arguments.is_empty():
		return
	var kind: = str(arguments[0])
	var value: = str(arguments[1]) if arguments.size() > 1 else ""
	match kind:
		"selected": selected.emit(value)
		"failed": failed.emit(value)
		"canceled": canceled.emit()
