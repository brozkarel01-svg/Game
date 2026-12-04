extends SceneTree

const Music = preload("res://scripts/colony_music.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func write_data(value: Variant, path: String = "user://music_test.json") -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value))
	file.close()

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# Observe any existing colony without ever replacing a player's save.
	var colony_existed := FileAccess.file_exists("user://colony.json")
	var colony_bytes := FileAccess.get_file_as_bytes("user://colony.json") if colony_existed else PackedByteArray()
	var music = Music.new()
	root.add_child(music)
	await process_frame
	check(not music.enabled and is_equal_approx(music.volume_linear, 0.25), "Music defaults were not quiet and disabled")
	check(music.player.stream is AudioStreamWAV, "Music asset did not load")
	var loop: AudioStreamWAV = music.player.stream
	if loop == null:
		music.free()
		quit(1)
		return
	check(is_equal_approx(loop.get_length(), 88.0) and loop.mix_rate == 22050 and not loop.stereo, "Music asset is outside its mobile memory/duration budget")
	check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_begin == 0 and loop.loop_end == 1940400, "Loop points do not span the exact original phrase")
	check(loop.data.size() < 4 * 1024 * 1024 and loop.data.size() > 100000, "Loop memory is missing or too large")
	check(not music.player.playing and not music.is_active(), "Music autoplays before consent")

	write_data({"version": 1, "enabled": true, "volume": 0.35})
	check(music.load_preferences("user://music_test.json"), "Valid stored music settings were rejected")
	check(music.enabled and is_equal_approx(music.volume_linear, 0.35), "Stored settings did not load")
	check(not music.player.playing, "An enabled preference bypassed the first gesture")
	var first_touch := InputEventScreenTouch.new()
	music._input(first_touch)
	check(not music.player.playing, "Released touch bypassed gesture activation")
	first_touch.pressed = true
	music._input(first_touch)
	await create_timer(0.48).timeout
	check(music.is_active() and music.player.playing, "First gesture did not activate opted-in audio")
	check(absf(music.player.volume_db - linear_to_db(0.35)) < 0.05, "Fade-in did not reach the chosen volume")
	music.player.seek(loop.get_length() - 0.08)
	await create_timer(0.24).timeout
	check(music.is_active() and music.player.get_playback_position() < 1.0, "The original phrase did not wrap at its loop boundary")
	var planning_position: float = music.player.get_playback_position()
	paused = true
	await create_timer(0.12).timeout
	check(music.is_active() and music.player.get_playback_position() > planning_position + 0.05, "Planning pause unexpectedly paused music")
	paused = false

	music.set_suspended(true)
	check(music.enabled and music.player.stream_paused and not music.is_active(), "Background suspension did not pause audio synchronously")
	check(is_equal_approx(music.player.volume_db, Music.SILENT_DB) and music._fade == null, "Background suspension left a pending fade or audible volume")
	var paused_position: float = music.player.get_playback_position()
	await create_timer(0.12).timeout
	check(absf(music.player.get_playback_position() - paused_position) < 0.02, "Suspended audio kept advancing")
	music.set_suspended(false)
	check(music.is_active() and is_equal_approx(music.player.volume_db, Music.SILENT_DB), "Returning audio did not resume quietly before fading in")
	await create_timer(0.48).timeout
	check(music.is_active() and not music.player.stream_paused, "Visible return failed to resume an activated loop")
	# Context loss can stop all further frame iterations, even during a fade.
	music.set_volume(0.45)
	paused = true
	music.set_suspended(true)
	check(music.player.stream_paused and music._fade == null, "Context loss waited for an unavailable frame to stop audio")
	var context_position: float = music.player.get_playback_position()
	OS.delay_msec(120)
	check(absf(music.player.get_playback_position() - context_position) < 0.02, "Audio advanced while context loss prevented frame iterations")
	check(is_equal_approx(music.player.volume_db, Music.SILENT_DB), "Context loss left the audio volume audible")
	music.set_suspended(false)
	paused = false
	await create_timer(0.48).timeout
	check(music.is_active() and absf(music.player.volume_db - linear_to_db(0.45)) < 0.05, "Context recovery did not fade back to the saved volume")

	music.set_enabled(false)
	await create_timer(0.48).timeout
	check(not music.enabled and music.player.stream_paused, "Music Off did not fade and pause")
	music.set_enabled(true)
	music.set_volume(0.0)
	await create_timer(0.48).timeout
	check(music.enabled and music.player.stream_paused and not music.is_active(), "Zero volume unexpectedly cleared preference or consumed active playback")
	music.set_volume(0.55)
	await create_timer(0.48).timeout
	check(music.is_active(), "Raising volume did not resume the enabled loop")
	music.set_volume(NAN)
	check(is_equal_approx(music.volume_linear, 0.55), "NaN corrupted audio settings")
	check(music.save_preferences("user://music_roundtrip.json"), "Could not save audio preferences")
	var restored = Music.new()
	root.add_child(restored)
	check(restored.load_preferences("user://music_roundtrip.json"), "Could not restore audio preferences")
	check(restored.enabled and is_equal_approx(restored.volume_linear, 0.55) and not restored.player.playing, "Audio round trip changed settings or bypassed autoplay restrictions")
	restored.set_enabled(true)
	await create_timer(0.48).timeout
	check(restored.is_active(), "The explicit Music On switch failed to unlock playback")

	for invalid in [null, [], {"version": true, "enabled": true, "volume": 0.5},
		{"version": 1, "enabled": "yes", "volume": 0.5}, {"version": 1, "enabled": true, "volume": -0.1},
		{"version": 1, "enabled": true, "volume": 1.1}, {"version": 1, "enabled": true}]:
		write_data(invalid)
		check(not restored.load_preferences("user://music_test.json"), "Malformed audio preferences were accepted")
		check(restored.enabled and is_equal_approx(restored.volume_linear, 0.55), "Malformed settings mutated the valid state")
	check(FileAccess.file_exists("user://colony.json") == colony_existed, "Audio preferences created or removed the colony save")
	if colony_existed:
		check(FileAccess.get_file_as_bytes("user://colony.json") == colony_bytes, "Audio preferences modified the colony save")
	music.free()
	restored.free()
	loop = null
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: original loop asset/bounds, first-gesture opt-in, smooth volume, independent preferences, background pause/resume and invalid settings rejection")
	quit(0 if failures == 0 else 1)
