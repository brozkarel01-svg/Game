extends SceneTree
## Render the real game into isolated viewports. No saves are loaded or written.
## Run with a real GL display, e.g. DISPLAY=:99 godot --path . --script tools/preview_chambers.gd -- /absolute/output
const CELL := Vector2i(300, 180)
const CROP := Rect2i(90, 306, 300, 180)
const STATES := ["empty", "full", "progress95", "progress96"]
var output_dir := "/workspace/qa/chambers/capture"
var compare_dir := ""
var scene: Control
var game_view: SubViewport
var captured := 0

class Board extends Control:
	var textures: Array[Texture2D] = []
	var names: Array[String] = []
	var heading := ""
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("201b16"))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(18, 29), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("eee1be"))
		for i in textures.size():
			var origin := Vector2(12 + i % 4 * 312, 48 + i / 4 * 216)
			draw_string(font, origin + Vector2(2, 16), names[i], HORIZONTAL_ALIGNMENT_LEFT, 300, 15, Color("dfcda5"))
			draw_texture(textures[i], origin + Vector2(0, 24))

func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		output_dir = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1:
		compare_dir = OS.get_cmdline_user_args()[1]
	_run.call_deferred()

func _run() -> void:
	assert(DisplayServer.get_name() != "headless", "Use a real GL display for pixel captures")
	DirAccess.make_dir_recursive_absolute(output_dir)
	root.size = Vector2i(64, 64)
	game_view = SubViewport.new()
	game_view.size = Vector2i(480, 900)
	game_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game_view.world_2d = World2D.new()
	game_view.gui_disable_input = true
	root.add_child(game_view)
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	game_view.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	await process_frame
	for state in STATES:
		var tiles: Array[Image] = []
		var names: Array[String] = []
		var kinds: Array = ["ROYAL"]
		kinds.append_array(Colony.ROOM_TYPES)
		for kind in kinds:
			_fixture(str(kind), state)
			var center: Vector2 = Vector2(240, 420) if kind == "ROYAL" else scene.colony.room_center(0)
			_frame(center, 1.0)
			await _render_frame()
			var tile := game_view.get_texture().get_image().get_region(CROP)
			assert(not tile.is_empty())
			tile.save_png(output_dir.path_join("%s-%s-1x.png" % [state, kind]))
			var doubled := tile.duplicate()
			doubled.resize(CELL.x * 2, CELL.y * 2, Image.INTERPOLATE_NEAREST)
			doubled.save_png(output_dir.path_join("%s-%s-2x.png" % [state, kind]))
			tiles.append(tile)
			names.append(("Royal chamber (complete)" if state.begins_with("progress") else "Royal chamber") if kind == "ROYAL" else tr(kind))
			captured += 1
		await _board(tiles, names, state)
		if not compare_dir.is_empty():
			var paired: Array[Image] = []
			var pair_names: Array[String] = []
			for i in kinds.size():
				var before := Image.load_from_file(compare_dir.path_join("%s-%s-1x.png" % [state, kinds[i]]))
				assert(before != null and not before.is_empty())
				paired.append(before)
				paired.append(tiles[i])
				pair_names.append("Before · " + names[i])
				pair_names.append("After · " + names[i])
			await _board(paired, pair_names, "compare-" + state)
	await _game_capture()
	var manifest := {"room_types": Colony.ROOM_TYPES, "states": STATES, "cells": captured, "world_zoom": 1.0, "cell_pixels": CELL, "double_scale": "nearest-neighbor", "renderer": "WorldView extends NestRenderer", "frozen_simulation_seconds": 60.0, "loaded_user_save": false, "royal_state": "complete in all boards", "comparison_source": compare_dir}
	var file := FileAccess.open(output_dir.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest, "\t"))
	file.close()
	scene.queue_free()
	game_view.queue_free()
	await process_frame
	print("PASS: captured ", captured, " actual-renderer chamber states, four1x/2xboards and real game views to ", output_dir)
	quit()

func _base(full: bool) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1.0
	c.elapsed = 60.0
	c.fungus = 100
	c.workers = 0
	c.sync_agents()
	c.food = 54 if full else 0
	c.protein_food = 22 if full else 0
	c.raw_protein = 22 if full else 0
	c.waste = 8 if full else 0
	c.clay_stock = 28 if full else 0
	return c

func _fixture(kind: String, state: String) -> void:
	var c := _base(state == "full")
	if kind != "ROYAL":
		assert(c.plan_room(kind, 0))
		c.room_at(0).progress = 0.95 if state == "progress95" else 0.96 if state == "progress96" else 1.0
		c.refresh_topology()
	scene.colony = c
	scene.paused = true
	scene.reset_visuals()
	scene.update_actor_motion(0)
	scene._process(0)

func _frame(center: Vector2, zoom_: float) -> void:
	var view: WorldView = scene.world_view
	view.camera.zoom = zoom_
	view.camera.viewport_size = Vector2(480, MapLayout.VIEW_HEIGHT)
	view.camera.scroll = center - MapCamera.WORLD.position - view.camera.viewport_size / (2.0 * zoom_)
	view.camera.clamp_position()
	view._commit_camera()
	view.queue_redraw()

func _render_frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _board(tiles: Array[Image], names: Array[String], state: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1260, 52 + ceili(tiles.size() / 4.0) * 216)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var board := Board.new()
	board.size = viewport.size
	for tile in tiles:
		board.textures.append(ImageTexture.create_from_image(tile))
	board.names = names
	board.heading = "Under the Roots | " + output_dir.get_file() + " | " + state + " | actual renderer, 1 world pixel = 1 image pixel"
	viewport.add_child(board)
	await _render_frame()
	var image := viewport.get_texture().get_image()
	image.save_png(output_dir.path_join("board-%s-1x.png" % state))
	image.resize(viewport.size.x * 2, viewport.size.y * 2, Image.INTERPOLATE_NEAREST)
	image.save_png(output_dir.path_join("board-%s-2x.png" % state))
	viewport.queue_free()
	await process_frame

func _game_capture() -> void:
	var c := _base(true)
	c.workers = 8
	c.sync_agents()
	for slot in Colony.ROOM_TYPES.size():
		assert(c.plan_room(Colony.ROOM_TYPES[slot], slot))
		c.room_at(slot).progress = 1.0
	c.refresh_topology()
	scene.colony = c
	scene.reset_visuals()
	scene.update_actor_motion(0)
	scene._process(0)
	_frame(Vector2(240, 600), 0.65)
	await _render_frame()
	game_view.get_texture().get_image().save_png(output_dir.path_join("game-chambers.png"))
	_frame(Vector2(240, 760), 0.40)
	await _render_frame()
	game_view.get_texture().get_image().save_png(output_dir.path_join("game-all-chambers.png"))
