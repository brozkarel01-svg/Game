extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	check(MapLayout.room_center(0) == Vector2(88, 551) and MapLayout.room_center(1) == Vector2(240, 551) and MapLayout.room_center(2) == Vector2(392, 551), "Existing founding plots moved")
	check(MapLayout.room_center(3).y != MapLayout.room_center(4).y and MapLayout.room_center(4).y != MapLayout.room_center(5).y, "Lower chambers still form a uniform row")
	check(MapLayout.neighbors(-1) == [0, 1, 2], "Royal chamber offers invalid entrances")
	check(not MapLayout.can_connect(0, 4) and not MapLayout.can_connect(2, 4) and not MapLayout.can_connect(4, 8), "A shortcut crossed solid rock")
	check(not MapLayout.can_connect(0, 8) and not MapLayout.can_connect(0, 2) and not MapLayout.can_connect(3, 3), "Long, skipping or self connection was accepted")
	check(not MapLayout.can_connect(-2, 0) and not MapLayout.can_connect(MapLayout.SLOT_COUNT, 0), "Out-of-map node accepted")
	for pair in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(3, 4), Vector2i(4, 5), Vector2i(6, 7), Vector2i(7, 8), Vector2i(1, 5), Vector2i(4, 6)]:
		check(MapLayout.can_connect(pair.x, pair.y), "Useful side/diagonal passage missing: %s" % pair)
	var edge_count := 0
	for a in range(-1, MapLayout.SLOT_COUNT):
		for b in MapLayout.neighbors(a):
			check(MapLayout.neighbors(b).has(a), "Connection is not reciprocal")
			var path := MapLayout.connection_path(a, b)
			check(path.size() >= 2, "Valid passage has no geometry")
			check(path[0].is_equal_approx(MapLayout.HUB if a == -1 else MapLayout.room_center(a)), "Passage has wrong source")
			check(path[-1].is_equal_approx(MapLayout.HUB if b == -1 else MapLayout.room_center(b)), "Passage has wrong destination")
			var backwards := MapLayout.connection_path(b, a)
			backwards.reverse()
			check(path == backwards, "Reverse passage follows different soil")
			# Returning an independent array protects shared geometry from callers.
			var before := path.duplicate()
			path[0] += Vector2(7, 11)
			check(MapLayout.connection_path(a, b) == before, "Caller mutated cached corridor")
			if a >= b:
				continue
			edge_count += 1
			var ribbon: PackedVector2Array = TunnelArt._visible_geometry(before, 12.0, 31 + a * 7 + b, 1.0).outer
			for point in ribbon:
				check(point.x > 0 and point.x < 480 and point.y > MapLayout.WORLD_TOP and point.y < MapLayout.WORLD_BOTTOM, "Passage bank leaves the map")
				for rock in EnvironmentArt.rocks():
					var distance: Vector2 = (point - rock.center) / (rock.radius + Vector2(1, 1))
					check(distance.length_squared() > 1, "A full-width passage bank cuts through rock")
				for slot in MapLayout.SLOT_COUNT:
					if slot in [a, b]:
						continue
					var distance := (point - MapLayout.room_center(slot)) / Vector2(67, 34)
					check(distance.length_squared() > 1, "A passage cuts through an unrelated chamber")
	check(edge_count == 23, "Unexpected set of feasible corridors")
	for slot in MapLayout.SLOT_COUNT:
		var parent := MapLayout.default_parent(slot)
		check(MapLayout.can_connect(parent, slot), "Default save-migration entrance is blocked")
		var access := MapLayout.path_to_slot(slot)
		check(access[0] == MapLayout.HUB and access[-1].is_equal_approx(MapLayout.room_center(slot)), "Legacy default access lost its endpoints")
	if failures == 0:
		print("PASS: staggered chambers, 23 safe full-width reciprocal passages, lateral/diagonal access, blocked rocks and stable cached geometry")
	quit(0 if failures == 0 else 1)
