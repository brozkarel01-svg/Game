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

func check_suspended(music, message: String) -> void:
	for track in [music.player, music.combat_player]:
		check(track.stream_paused and is_equal_approx(track.volume_db, Music.SILENT_DB), message)
	check(not music.is_active(), message)

func check_selected(music, combat: bool, message: String) -> void:
	var selected: AudioStreamPlayer = music.combat_player if combat else music.player
	var other: AudioStreamPlayer = music.player if combat else music.combat_player
	check(music.is_active() and selected.playing and not selected.stream_paused, message)
	check(absf(selected.volume_db - linear_to_db(music.volume_linear)) < 0.05, message + ": selected volume")
	check(other.stream_paused or not other.playing, message + ": inactive track keeps playing")
	check(is_equal_approx(other.volume_db, Music.SILENT_DB), message + ": inactive track audible")

func check_main_combat_routing() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.colony.chamber_ready = true
	scene.colony.founding_progress = 1.0
	scene.colony.workers = 3
	scene.colony.sync_agents()
	scene.colony.elapsed = Colony.DANGER_START + 1.0
	scene._process(0)
	check(scene.colony.danger_warning() and not scene.music.combat_active, "A spider warning incorrectly selected combat music")
	scene.colony.elapsed = Colony.DANGER_START + Colony.DANGER_WARNING
	scene._process(0)
	check(scene.colony.danger_active() and not scene.music.combat_active, "A spider without an expedition incorrectly selected combat music")
	check(scene.colony.dispatch_expedition(), "Music integration fixture could not dispatch an expedition")
	scene._process(0)
	check(scene.colony.expedition_status() == "travelling" and not scene.music.combat_active, "Travelling ants incorrectly selected combat music")
	for agent in scene.colony.agents:
		agent.phase = "combat"
		agent.travel = 1.0
	scene._process(0)
	check(scene.colony.expedition_status() == "guarding" and not scene.music.combat_active, "Guarding distant from the spider incorrectly selected combat music")
	scene.colony.elapsed += 6.0
	scene._process(0)
	check(scene.colony.expedition_status() == "fighting" and scene.music.combat_active, "Actual contact did not select combat music through main")
	check(not scene.music.player.playing and not scene.music.combat_player.playing, "Main's combat routing bypassed gesture opt-in")
	scene.colony.retreat_expedition()
	scene._process(0)
	await create_timer(Music.COMBAT_RELEASE_SECONDS + 0.08).timeout
	check(not scene.music.combat_active, "Retreat did not release combat music through main")
	scene.free()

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
	check(music.process_mode == Node.PROCESS_MODE_ALWAYS, "Planning pause can stop music transitions")
	check(music.player.stream is AudioStreamWAV and music.combat_player.stream is AudioStreamWAV, "Music assets did not load")
	var loop: AudioStreamWAV = music.player.stream
	var combat_loop: AudioStreamWAV = music.combat_player.stream
	if loop == null or combat_loop == null:
		music.free()
		quit(1)
		return
	for track in [loop, combat_loop]:
		check(track.mix_rate == 22050 and not track.stereo and track.format == AudioStreamWAV.FORMAT_QOA, "Music asset is outside its mobile format budget")
		check(track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.loop_begin == 0 and track.loop_end == int(round(track.get_length() * track.mix_rate)), "Loop points do not span the exact phrase")
		check(track.data.size() < 4 * 1024 * 1024 and track.data.size() > 100000, "Loop memory is missing or too large")
	check(is_equal_approx(loop.get_length(), 80.0) and is_equal_approx(combat_loop.get_length(), 60.0), "Music phrase lengths changed")
	check(loop.data.size() + combat_loop.data.size() < 7 * 1024 * 1024, "Combined music exceeds its mobile memory budget")
	check(not music.player.playing and not music.combat_player.playing and not music.is_active(), "Music autoplays before consent")
	music.set_combat(true)
	check(not music.player.playing and not music.combat_player.playing, "Combat bypassed disabled music")
	music.set_combat(false)
	await create_timer(Music.COMBAT_RELEASE_SECONDS + 0.08).timeout

	write_data({"version": 1, "enabled": true, "volume": 0.35})
	check(music.load_preferences("user://music_test.json"), "Valid stored music settings were rejected")
	check(music.enabled and is_equal_approx(music.volume_linear, 0.35), "Stored settings did not load")
	check(not music.player.playing and not music.combat_player.playing, "An enabled preference bypassed the first gesture")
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

	music.set_combat(true)
	await create_timer(0.25).timeout
	check(music.player.playing and not music.player.stream_paused and music.combat_player.playing and not music.combat_player.stream_paused, "Combat did not crossfade both tracks")
	check(music.player.volume_db > Music.SILENT_DB and music.combat_player.volume_db > Music.SILENT_DB, "Combat transition cut or kept a track muted")
	music.set_suspended(true)
	check(music.enabled, "Suspension cleared the music preference")
	check_suspended(music, "Background suspension during a crossfade did not pause and silence both tracks synchronously")
	var paused_position: float = music.player.get_playback_position()
	var combat_paused_position: float = music.combat_player.get_playback_position()
	await create_timer(0.12).timeout
	check(absf(music.player.get_playback_position() - paused_position) < 0.02 and absf(music.combat_player.get_playback_position() - combat_paused_position) < 0.02, "Suspended audio kept advancing")
	music.set_suspended(false)
	check(absf(music.combat_player.get_playback_position() - combat_paused_position) < 0.04, "Visible return restarted the combat phrase instead of resuming it")
	check(music.is_active() and music.combat_player.volume_db <= Music.SILENT_DB, "Returning audio did not resume quietly before fading in")
	await create_timer(Music.CROSSFADE_SECONDS + 0.08).timeout
	check_selected(music, true, "Visible return failed to resume combat music")
	music.combat_player.seek(combat_loop.get_length() - 0.08)
	await create_timer(0.24).timeout
	check(music.combat_player.get_playback_position() < 1.0, "Combat phrase did not wrap at its loop boundary")
	# Context loss can stop all further frame iterations, even during a fade.
	music.set_volume(0.45)
	paused = true
	music.set_suspended(true)
	check_suspended(music, "Context loss waited for an unavailable frame to stop both tracks")
	var context_position: float = music.combat_player.get_playback_position()
	OS.delay_msec(120)
	check(absf(music.combat_player.get_playback_position() - context_position) < 0.02, "Audio advanced while context loss prevented frame iterations")
	check_suspended(music, "Context loss left audio audible")
	music.set_suspended(false)
	paused = false
	await create_timer(0.48).timeout
	check_selected(music, true, "Context recovery did not fade back to combat at the saved volume")

	# A new fight during the release tail must cancel the pending return to calm.
	music.set_combat(false)
	await create_timer(0.5).timeout
	check_selected(music, true, "Combat did not retain its short release tail")
	music.set_combat(true)
	await create_timer(Music.COMBAT_RELEASE_SECONDS + 0.1).timeout
	check_selected(music, true, "A stale release timer interrupted a renewed fight")
	# The real main loop sends false every frame; that must not restart the tail.
	# Tree pause still lets the music's real-time release and crossfade finish.
	paused = true
	var release_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - release_started < (Music.COMBAT_RELEASE_SECONDS + Music.CROSSFADE_SECONDS + 0.15) * 1000:
		music.set_combat(false)
		await process_frame
	check_selected(music, false, "Repeated noncombat frames or planning pause prevented the return to calm")
	paused = false

	music.set_combat(true)
	await create_timer(0.2).timeout
	music.set_enabled(false)
	await create_timer(0.48).timeout
	check(not music.enabled, "Music Off did not clear the enabled preference")
	check_suspended(music, "Music Off during a crossfade did not fade and pause both tracks")
	music.set_enabled(true)
	music.set_volume(0.0)
	await create_timer(0.48).timeout
	check(music.enabled, "Zero volume unexpectedly cleared the music preference")
	check_suspended(music, "Zero volume did not pause both tracks")
	music.set_volume(0.55)
	await create_timer(0.48).timeout
	check_selected(music, true, "Raising volume did not resume the current combat loop")
	music.set_volume(NAN)
	check(is_equal_approx(music.volume_linear, 0.55), "NaN corrupted audio settings")
	check(music.save_preferences("user://music_roundtrip.json"), "Could not save audio preferences")
	var preferences = JSON.parse_string(FileAccess.get_file_as_string("user://music_roundtrip.json"))
	check(preferences.size() == 3 and preferences.has_all(["version", "enabled", "volume"]) and preferences.version == 1, "Transient combat state leaked into audio preferences")
	var restored = Music.new()
	root.add_child(restored)
	restored.set_combat(true)
	check(restored.load_preferences("user://music_roundtrip.json"), "Could not restore audio preferences")
	check(restored.enabled and is_equal_approx(restored.volume_linear, 0.55) and not restored.player.playing and not restored.combat_player.playing, "Loading opted-in settings during combat bypassed the first gesture")
	restored.set_enabled(true)
	await create_timer(0.48).timeout
	check_selected(restored, true, "The explicit Music On switch failed to unlock combat playback")

	for invalid in [null, [], {"version": true, "enabled": true, "volume": 0.5},
		{"version": 1, "enabled": "yes", "volume": 0.5}, {"version": 1, "enabled": true, "volume": -0.1},
		{"version": 1, "enabled": true, "volume": 1.1}, {"version": 1, "enabled": true}]:
		write_data(invalid)
		check(not restored.load_preferences("user://music_test.json"), "Malformed audio preferences were accepted")
		check(restored.enabled and is_equal_approx(restored.volume_linear, 0.55), "Malformed settings mutated the valid state")
	await check_main_combat_routing()
	check(FileAccess.file_exists("user://colony.json") == colony_existed, "Audio preferences created or removed the colony save")
	if colony_existed:
		check(FileAccess.get_file_as_bytes("user://colony.json") == colony_bytes, "Audio preferences modified the colony save")
	music.free()
	restored.free()
	loop = null
	combat_loop = null
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: bounded ambient/combat loops, opt-in, crossfade and release tail, combat reentry, planning pause, synchronous background silence, independent preferences and invalid settings rejection")
	quit(0 if failures == 0 else 1)
