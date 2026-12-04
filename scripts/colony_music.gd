class_name ColonyMusic
extends Node

# Original prerecorded loop: audio work is done by Godot, never per game frame.
# Settings live separately from colony saves and survive starting a new colony.
const MUSIC_PATH := "res://assets/audio/woodland_loop.wav"
const PREFS_PATH := "user://audio_settings.json"
const FADE_SECONDS := 0.4
const SILENT_DB := -80.0
var enabled := false
var volume_linear := 0.25
var suspended := false
var player: AudioStreamPlayer
var _gesture_activated := false
var _fade: Tween

func _ready() -> void:
	# Planning/game pause may keep music playing; app visibility uses suspended.
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.name = "WoodlandMusic"
	player.stream = load(MUSIC_PATH)
	if player.stream is AudioStreamWAV:
		var loop: AudioStreamWAV = player.stream
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(round(loop.get_length() * loop.mix_rate))
	player.volume_db = SILENT_DB
	add_child(player)
	# The caller explicitly loads preferences. Loading never unlocks autoplay.

func _input(event: InputEvent) -> void:
	if _gesture_activated:
		return
	if event is InputEventScreenTouch and event.pressed:
		activate_from_gesture()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		activate_from_gesture()

func is_enabled() -> bool:
	return enabled

func is_active() -> bool:
	return _wanted() and player != null and player.playing and not player.stream_paused

func activate_from_gesture() -> void:
	_gesture_activated = true
	_sync_playback()

func set_enabled(value: bool) -> void:
	enabled = value
	# This setter is called by the user's Music switch; stored preferences use
	# load_preferences() so an enabled preference cannot autoplay on its own.
	if value:
		_gesture_activated = true
	_sync_playback()
	save_preferences()

func set_volume(value: float) -> void:
	if not is_finite(value):
		return
	var next := clampf(value, 0.0, 1.0)
	if is_equal_approx(volume_linear, next):
		return
	volume_linear = next
	_sync_playback()
	save_preferences()

func set_suspended(value: bool) -> void:
	if suspended == value:
		return
	suspended = value
	if value:
		# A background/context-loss notification can be the final game frame.
		# Pause synchronously; a Tween may never receive its next iteration.
		if _fade != null and _fade.is_valid():
			_fade.kill()
		_fade = null
		if player != null:
			player.stream_paused = true
			player.volume_db = SILENT_DB
	else:
		_sync_playback()

func _wanted() -> bool:
	return enabled and _gesture_activated and not suspended and volume_linear > 0.0

func _sync_playback() -> void:
	if player == null or player.stream == null or not is_inside_tree():
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if _wanted():
		if not player.playing:
			player.volume_db = SILENT_DB
			player.play()
		player.stream_paused = false
		_fade = create_tween()
		_fade.tween_property(player, "volume_db", linear_to_db(volume_linear), FADE_SECONDS)
	else:
		if not player.playing or player.stream_paused:
			player.volume_db = SILENT_DB
			return
		_fade = create_tween()
		_fade.tween_property(player, "volume_db", SILENT_DB, FADE_SECONDS)
		_fade.tween_callback(func():
			if not _wanted() and player != null:
				player.stream_paused = true)

func load_preferences(path: String = PREFS_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.has_all(["version", "enabled", "volume"]):
		return false
	if typeof(data.version) not in [TYPE_FLOAT, TYPE_INT] or data.version != 1 or not data.enabled is bool:
		return false
	if typeof(data.volume) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(data.volume)) or data.volume < 0 or data.volume > 1:
		return false
	enabled = data.enabled
	volume_linear = float(data.volume)
	_sync_playback()
	return true

func save_preferences(path: String = PREFS_PATH) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 1, "enabled": enabled, "volume": volume_linear}, "", true, true))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func _exit_tree() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if player != null:
		player.stream_paused = false
		player.stop()
		player.stream = null
