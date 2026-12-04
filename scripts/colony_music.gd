class_name ColonyMusic
extends Node

# Original prerecorded scores: playback and crossfades use native Godot audio.
# Settings live separately from colony saves and survive starting a new colony.
const MUSIC_PATH := "res://assets/audio/woodland_loop.wav"
const COMBAT_MUSIC_PATH := "res://assets/audio/combat_loop.wav"
const CROSSFADE_SECONDS := 1.2
const COMBAT_RELEASE_SECONDS := 2.0
const PREFS_PATH := "user://audio_settings.json"
const FADE_SECONDS := 0.4
const SILENT_DB := -80.0
var enabled := false
var volume_linear := 0.25
var suspended := false
var player: AudioStreamPlayer
var combat_player: AudioStreamPlayer
var combat_active := false
var _combat_requested := false
var _combat_release_left := 0.0
var _gesture_activated := false
var _fade: Tween

func _ready() -> void:
	# Planning/game pause may keep music playing; app visibility uses suspended.
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = _make_player("WoodlandMusic", MUSIC_PATH)
	combat_player = _make_player("CombatMusic", COMBAT_MUSIC_PATH)
	# The caller explicitly loads preferences. Loading never unlocks autoplay.

func _make_player(track_name: String, path: String) -> AudioStreamPlayer:
	var track := AudioStreamPlayer.new()
	track.name = track_name
	track.stream = load(path)
	if track.stream is AudioStreamWAV:
		var loop: AudioStreamWAV = track.stream
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(round(loop.get_length() * loop.mix_rate))
	track.volume_db = SILENT_DB
	add_child(track)
	return track

func _process(delta: float) -> void:
	if suspended or _combat_release_left <= 0.0:
		return
	_combat_release_left = maxf(0.0, _combat_release_left - delta)
	if _combat_release_left == 0.0:
		combat_active = false
		_sync_playback(CROSSFADE_SECONDS)

func set_combat(value: bool) -> void:
	if value:
		_combat_release_left = 0.0
		if not combat_active:
			combat_active = true
			_sync_playback(CROSSFADE_SECONDS)
	elif _combat_requested:
		# Called every frame; repeated false must not restart this real-time hold.
		_combat_release_left = COMBAT_RELEASE_SECONDS
	_combat_requested = value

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
	var track := combat_player if combat_active else player
	return _wanted() and track != null and track.playing and not track.stream_paused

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
		for track in [player, combat_player]:
			if track != null:
				track.stream_paused = true
				track.volume_db = SILENT_DB
	else:
		_sync_playback()

func _wanted() -> bool:
	return enabled and _gesture_activated and not suspended and volume_linear > 0.0

func _sync_playback(duration: float = FADE_SECONDS) -> void:
	if player == null or combat_player == null or not is_inside_tree():
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	var selected := combat_player if combat_active else player
	_fade = create_tween().set_parallel(true)
	for track in [player, combat_player]:
		var audible: bool = _wanted() and track == selected
		if audible:
			# Godot reports playing=false for a paused stream; retain its position.
			if not track.has_stream_playback():
				track.volume_linear = 0.0
				track.play()
			track.stream_paused = false
		# Linear gains keep the shared theme audible through the crossfade.
		_fade.tween_property(track, "volume_linear", volume_linear if audible else 0.0, duration)
	_fade.chain().tween_callback(_pause_unwanted)

func _pause_unwanted() -> void:
	var selected := combat_player if combat_active else player
	for track in [player, combat_player]:
		if not _wanted() or track != selected:
			track.stream_paused = true
			track.volume_db = SILENT_DB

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
	for track in [player, combat_player]:
		if track != null:
			track.stream_paused = false
			track.stop()
			track.stream = null
