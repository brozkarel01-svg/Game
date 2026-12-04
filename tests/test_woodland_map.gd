extends SceneTree

var failures := 0

class StaticWoodland extends EnvironmentLayer:
	var draws := 0
	func _draw() -> void:
		draws += 1
		super._draw()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func map_geometry() -> void:
	# These coordinates belong to saves made before the woodland expansion.
	var original_centers := [Vector2(88, 551), Vector2(240, 551), Vector2(392, 551), Vector2(88, 711), Vector2(240, 775), Vector2(392, 695), Vector2(88, 935), Vector2(240, 967), Vector2(392, 911)]
	var original_rocks := [Vector2(55, 330), Vector2(255, 311), Vector2(434, 450), Vector2(33, 490), Vector2(165, 634), Vector2(317, 663), Vector2(155, 820), Vector2(320, 846), Vector2(224, 1038)]
	for i in original_centers.size():
		check(MapLayout.room_center(i) == original_centers[i], "Expansion moved a saved chamber")
		check(MapLayout.ROCKS[i].center == original_rocks[i], "Expansion moved an existing rock landmark")
	check(MapLayout.SLOT_COUNT == 12, "Expanded map does not provide a fourth chamber level")
	for slot in MapLayout.SLOT_COUNT:
		var parent := MapLayout.default_parent(slot)
		check(MapLayout.can_connect(parent, slot), "A chamber has no default migration entrance: %d" % slot)
		var route := MapLayout.path_to_slot(slot)
		check(route.size() > 1 and route[0] == MapLayout.HUB and route[-1].is_equal_approx(MapLayout.room_center(slot)), "Expanded chamber is disconnected from the queen")
	for pair in [Vector2i(6, 9), Vector2i(7, 10), Vector2i(8, 11), Vector2i(9, 10), Vector2i(10, 11)]:
		check(MapLayout.can_connect(pair.x, pair.y), "Deep rooms cannot connect vertically or laterally")
	var old_edge_count := 0
	var all_edge_count := 0
	for a in range(-1, MapLayout.SLOT_COUNT):
		for b in MapLayout.neighbors(a):
			if a >= b:
				continue
			all_edge_count += 1
			if b < original_centers.size():
				old_edge_count += 1
			var path := MapLayout.connection_path(a, b)
			var reverse_path := MapLayout.connection_path(b, a)
			reverse_path.reverse()
			check(path == reverse_path, "Expanded corridor is not reciprocal")
			var copy := path.duplicate()
			path[0] += Vector2(12, 5)
			check(MapLayout.connection_path(a, b) == copy, "A caller changed cached map geometry")
			var bank: PackedVector2Array = TunnelArt._visible_geometry(copy, 12.0, 31 + a * 7 + b, 1.0).outer
			for point in bank:
				check(point.is_finite() and point.x > MapLayout.WORLD_LEFT and point.x < MapLayout.WORLD_RIGHT and point.y > MapLayout.WORLD_TOP and point.y < MapLayout.WORLD_BOTTOM, "Expanded corridor bank leaves the world")
				for rock in MapLayout.ROCKS:
					var relative: Vector2 = (point - rock.center) / (rock.radius + Vector2.ONE)
					check(relative.length_squared() > 1, "Full-width deep corridor intersects a rock")
				for slot in MapLayout.SLOT_COUNT:
					if slot == a or slot == b:
						continue
					var relative := (point - MapLayout.room_center(slot)) / Vector2(67, 34)
					check(relative.length_squared() > 1, "Expanded passage cuts into an unrelated chamber")
	check(old_edge_count == 17 and all_edge_count > old_edge_count, "Expansion removed an existing passage instead of extending the network")

func woodland_geometry() -> void:
	var trees := EnvironmentArt.trees()
	var roots := EnvironmentArt.roots()
	check(trees.size() == 13 and roots.size() > trees.size() and roots.size() < 160, "Woodland geometry is missing or unexpectedly unbounded")
	check(is_same(trees, EnvironmentArt.trees()) and is_same(roots, EnvironmentArt.roots()), "Static woodland geometry is rebuilt for each request")
	for i in trees.size():
		var tree: Dictionary = trees[i]
		check(tree.base == roots[i].path[0], "A tree trunk has no matching underground root")
		for shape in [tree.trunk, tree.light]:
			check(Geometry2D.triangulate_polygon(shape).size() > 0, "Tree bark has an invalid polygon")
		for canopy in tree.canopies:
			check(Geometry2D.triangulate_polygon(canopy.shape).size() > 0, "Foliage silhouette cannot be drawn")
			for point in canopy.shape:
				check(point.is_finite() and point.y >= MapLayout.WORLD_TOP and point.y < 247, "Tree crown is clipped by the map top or covers the surface trail")
	for root in roots:
		check(root.path.size() > 2 and Geometry2D.triangulate_polygon(root.body).size() > 0, "Tapered root has invalid geometry")
		for point in root.path:
			check(point.is_finite() and point.y >= 267 and point.y < MapLayout.WORLD_BOTTOM, "A root leaves the soil")
		for rootlet in root.rootlets:
			for point in rootlet:
				check(point.is_finite(), "Fine rootlet contains an invalid coordinate")

func camera_frames() -> void:
	var camera := MapCamera.new()
	for tree in EnvironmentArt.trees():
		for canopy in tree.canopies:
			for point in canopy.shape:
				var screen := camera.world_to_view(point)
				check(screen.y >= 0 and screen.y < camera.viewport_size.y, "Default camera crops the new trees")
	check(camera.world_to_view(Vector2(240, 590)).y < camera.viewport_size.y, "Default view crops the first chamber labels")
	for slot in range(9, MapLayout.SLOT_COUNT):
		camera.scroll.y = MapLayout.room_center(slot).y - MapLayout.WORLD_TOP - 180
		camera.clamp_position()
		var screen := camera.world_to_view(MapLayout.room_center(slot))
		check(screen.y > 40 and screen.y < camera.viewport_size.y - 40, "Camera cannot bring a deep chamber into view")
		check(camera.view_to_world(screen).distance_to(MapLayout.room_center(slot)) < 0.001, "Deep chamber targeting lost world coordinates")
	camera.fit_world()
	check(is_equal_approx(camera.world_to_view(Vector2(240, MapLayout.WORLD_TOP)).y, camera.padding().y), "Overview crops the widened forest canopy")
	check(is_equal_approx(camera.world_to_view(Vector2(240, MapLayout.WORLD_BOTTOM)).y, camera.viewport_size.y - camera.padding().y), "Overview crops expanded soil")
	check(is_equal_approx(camera.world_to_view(Vector2(MapLayout.WORLD_LEFT, 500)).x, 0) and is_equal_approx(camera.world_to_view(Vector2(MapLayout.WORLD_RIGHT, 500)).x, camera.viewport_size.x), "Overview crops the horizontal expansion")
	camera.reset()
	check(is_equal_approx(camera.zoom, MapCamera.DEFAULT_ZOOM) and camera.scroll.is_equal_approx(MapCamera.DEFAULT_SCROLL), "Reset does not restore the woodland framing")

func _initialize() -> void:
	map_geometry()
	woodland_geometry()
	camera_frames()
	call_deferred("draw_static_layer")

func draw_static_layer() -> void:
	var layer := StaticWoodland.new()
	root.add_child(layer)
	await process_frame
	await process_frame
	var first_draws := layer.draws
	for i in 5:
		await process_frame
	check(first_draws == 1 and layer.draws == first_draws, "Static terrain is not retained between colony frames")
	layer.free()
	if failures == 0:
		print("PASS: 12 reachable chambers, preserved saves and 17 old passages, safe full-width expansion, cached connected trees/roots, complete camera framing and retained terrain draw")
	quit(0 if failures == 0 else 1)
