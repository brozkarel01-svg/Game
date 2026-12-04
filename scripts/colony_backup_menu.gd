class_name ColonyBackupMenu
extends Node

var controller: Control
var dialog: AcceptDialog
var confirmation: ConfirmationDialog
var picker: FileDialog
var status: Label
var browser: BackupBrowser
var pending: Colony
var export_button: Button
var import_button: Button
var _exporting: = false
var _picking: = false

func _ready() -> void :
	dialog = AcceptDialog.new()
	dialog.theme = controller.theme
	dialog.title = tr("BACKUP_TITLE")
	dialog.ok_button_text = tr("CLOSE")
	dialog.min_size = Vector2i(400, 390)
	add_child(dialog)
	dialog.get_label().hide()
	var content: = VBoxContainer.new()
	content.position = Vector2(18, 14)
	content.size = Vector2(364, 310)
	content.add_theme_constant_override("separation", 14)
	dialog.add_child(content)
	var help: = Label.new()
	help.text = tr("BACKUP_HELP")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(364, 100)
	help.add_theme_font_size_override("font_size", 15)
	content.add_child(help)
	export_button = controller.dialog_button("BACKUP_EXPORT", export_current)
	content.add_child(export_button)
	import_button = controller.dialog_button("BACKUP_IMPORT", choose_import)
	content.add_child(import_button)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(364, 60)
	status.add_theme_font_size_override("font_size", 14)
	content.add_child(status)

	confirmation = ConfirmationDialog.new()
	confirmation.theme = controller.theme
	confirmation.title = tr("BACKUP_REPLACE_TITLE")
	confirmation.ok_button_text = tr("BACKUP_REPLACE")
	confirmation.cancel_button_text = tr("CANCEL")
	confirmation.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation.get_label().custom_minimum_size = Vector2(364, 180)
	confirmation.confirmed.connect(confirm_import)
	confirmation.canceled.connect(cancel_import)
	add_child(confirmation)

	if OS.has_feature("web"):
		browser = BackupBrowser.new()
		browser.initialize()
		browser.selected.connect(receive_text)
		browser.failed.connect(show_error)
		browser.canceled.connect( func(): status.text = "")
		dialog.visibility_changed.connect( func():
			if not dialog.visible:
				browser.dispose())
	else:
		picker = FileDialog.new()
		picker.theme = controller.theme
		picker.access = FileDialog.ACCESS_FILESYSTEM
		picker.use_native_dialog = true
		picker.filters = PackedStringArray(["*.json ; " + tr("BACKUP_FILE_FILTER")])
		picker.file_selected.connect(file_selected)
		picker.canceled.connect( func():
			_picking = false
			open())
		add_child(picker)
		var documents: = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		picker.current_dir = documents if DirAccess.dir_exists_absolute(documents) else OS.get_user_data_dir()

func _exit_tree() -> void :
	if browser != null:
		browser.dispose()

func open() -> void :
	controller.world_view.cancel_gesture()
	status.text = ""
	dialog.popup_centered(Vector2i(400, 390))

func is_open() -> bool:
	return dialog.visible or confirmation.visible or _picking or (picker != null and picker.visible)

func is_confirming() -> bool:
	return confirmation.visible

func export_current() -> void :
	var filename: = "under-the-roots-" + Time.get_date_string_from_system() + ".json"
	if browser != null:
		var payload: = ColonyBackup.encode(controller.colony, controller.paused, Time.get_unix_time_from_system())
		status.text = tr("BACKUP_DOWNLOAD_STARTED" if browser.download(payload, filename) else "BACKUP_IO_ERROR")
	else:
		_exporting = true
		_picking = true
		picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		picker.title = tr("BACKUP_EXPORT")
		picker.current_file = filename
		dialog.hide()
		picker.popup_centered(Vector2i(420, 620))

func choose_import() -> void :
	pending = null
	status.text = ""
	if browser != null:
		browser.pick()
	else:
		_exporting = false
		_picking = true
		picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		picker.title = tr("BACKUP_IMPORT")
		picker.current_file = ""
		dialog.hide()
		picker.popup_centered(Vector2i(420, 620))

func file_selected(path: String) -> void :
	_picking = false
	open()
	if _exporting:
		var payload: = ColonyBackup.encode(controller.colony, controller.paused, Time.get_unix_time_from_system())
		var result: = Colony.write_snapshot_file(path, payload)
		status.text = tr("BACKUP_EXPORTED" if result == OK else "BACKUP_IO_ERROR")
	else:
		receive_result(ColonyBackup.read_file(path))

func receive_text(payload: String) -> void :

	if dialog.visible:
		receive_result(ColonyBackup.decode(payload))

func receive_result(result: Dictionary) -> void :
	pending = null
	if not result.ok:
		show_error(result.error)
		return
	pending = result.candidate
	var date: = format_backup_date(pending.saved_at)
	confirmation.dialog_text = tr("BACKUP_CONFIRM") % [pending.workers, pending.rooms.size(), pending.food, date]
	dialog.hide()
	confirmation.popup_centered(Vector2i(400, 320))

func cancel_import() -> void :
	pending = null
	confirmation.hide()
	open()

func confirm_import() -> void :
	if pending == null:
		return
	var candidate: = pending
	pending = null
	confirmation.hide()
	if controller.install_backup(candidate) != OK:
		open()
		show_error("BACKUP_IO_ERROR")
	else:
		dialog.hide()

func show_error(key: String) -> void :
	status.text = tr(key)

func format_backup_date(timestamp: float) -> String:
	# External saves can contain finite floats larger than int64. Keep those
	# values out of the integer conversion and the date shown to the player.
	if not is_finite(timestamp) or timestamp <= 0 or timestamp > 253402300799.0:
		return tr("BACKUP_OLD_DATE")
	return Time.get_datetime_string_from_unix_time(int(timestamp)).replace("T", " ") + " UTC"
