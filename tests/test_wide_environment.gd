extends SceneTree

var failures := 0

class TerrainProbe extends EnvironmentLayer:
	var draws := 0
	func _draw() -> void:
		draws += 1
		super._draw()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func inside_world(point: Vector2, soil_only: bool = false) -> bool:
	return point.is_finite() and point.x >= MapLayout.WORLD_LEFT - 0.1 and point.x <= MapLayout.WORLD_RIGHT + 0.1 and point.y >= (267 if soil_only else MapLayout.WORLD_TOP) and point.y < MapLayout.WORLD_BOTTOM

func test_forest() -> void:
	var trees := EnvironmentArt.trees()
	var roots := EnvironmentArt.roots()
	check(trees.size() == 13 and roots.size() > trees.size() and roots.size() < 160, "Wider forest is incomplete or its geometry is unbounded")
	check(is_same(trees, EnvironmentArt.trees()) and is_same(roots, EnvironmentArt.roots()), "Forest requests allocate new terrain geometry")
	var original_bases := [Vector2(54, 267), Vector2(204, 267), Vector2(444, 267)]
	var left_trees := 0
	var right_trees := 0
	var canopy_fingerprints: Dictionary = {}
	for i in trees.size():
		var tree: Dictionary = trees[i]
		if i < original_bases.size():
			check(tree.base == original_bases[i], "Wider woodland moved an original trunk")
		check(roots[i].path[0] == tree.base, "Visible tree has no connected main underground root")
		if tree.base.x < 0:
			left_trees += 1
		elif tree.base.x > 480:
			right_trees += 1
		for polygon in [tree.trunk, tree.light]:
			check(Geometry2D.triangulate_polygon(polygon).size() > 0, "A wider forest trunk cannot be drawn")
		var signature := PackedVector2Array()
		for canopy in tree.canopies:
			check(Geometry2D.triangulate_polygon(canopy.shape).size() > 0, "A wider canopy cannot be triangulated")
			for point in canopy.shape:
				check(inside_world(point) and point.y < 247, "Foliage leaves the world or hides the playable surface trail")
				signature.append(point - tree.base)
		canopy_fingerprints[hash(signature)] = true
	check(left_trees >= 5 and right_trees >= 5, "New woodland exists on only one side of the old map")
	check(canopy_fingerprints.size() == trees.size(), "Forest repeats identical copied canopy shapes")
	for root in roots:
		check(Geometry2D.triangulate_polygon(root.body).size() > 0 and Geometry2D.triangulate_polygon(root.shadow).size() > 0, "A cached root ribbon has invalid geometry")
		for point in root.path:
			check(inside_world(point, true), "A main or branch root leaves the wider soil")
		for rootlet in root.rootlets:
			for point in rootlet:
				check(inside_world(point, true), "A fine root hair leaves the soil")

func test_soil() -> void:
	var soil := EnvironmentArt.soil_details()
	check(is_same(soil, EnvironmentArt.soil_details()), "Earth texture details are regenerated for each request")
	check(soil.patches.size() >= 50 and soil.patches.size() < 100, "Clay and root pockets are absent or unbounded")
	var root_pockets := 0
	for patch in soil.patches:
		check(Geometry2D.triangulate_polygon(patch.shape).size() > 0, "A soil deposit cannot be triangulated")
		if patch.kind == "root_pocket":
			root_pockets += 1
		for point in patch.shape:
			check(inside_world(point, true), "A clay or humus patch leaves the ground")
	check(root_pockets == EnvironmentArt.trees().size(), "Trees are missing the humus pockets around their roots")
	var columns := [0, 0, 0, 0, 0]
	var grains := 0
	for batch in soil.grains:
		check(batch.size() % 2 == 0, "Soil grain line batch has an unmatched endpoint")
		for i in range(0, batch.size(), 2):
			var point: Vector2 = batch[i]
			check(inside_world(point, true) and inside_world(batch[i + 1], true), "Grain texture leaves the soil")
			columns[clampi(int((point.x - MapLayout.WORLD_LEFT) / 480.0), 0, 4)] += 1
			grains += 1
	check(grains == 3600, "Soil texture changed its bounded feature budget")
	for count in columns:
		check(count > 550 and count < 900, "A newly exposed horizontal region is empty or excessively dense")
	check(soil.chips.size() == 310 and soil.cracks.size() == 175, "Wider mineral and fissure feature budgets are invalid")

func _initialize() -> void:
	test_forest()
	test_soil()
	call_deferred("test_retained_layer")

func test_retained_layer() -> void:
	var layer := TerrainProbe.new()
	root.add_child(layer)
	await process_frame
	await process_frame
	check(layer.draws == 1, "Terrain was not drawn once on creation")
	var cached_soil := EnvironmentArt.soil_details()
	for i in 6:
		layer.position += Vector2(130, -15)
		layer.scale *= 0.95
		await process_frame
	check(layer.draws == 1 and is_same(cached_soil, EnvironmentArt.soil_details()), "Camera motion rebuilt the static woodland draw list or soil cache")
	layer.free()
	if failures == 0:
		print("PASS: full-width varied forest with original trunks, attached roots and fine hairs, distributed clay/humus/minerals, bounded shared caches and retained camera transforms")
	quit(0 if failures == 0 else 1)
