extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	var trees := EnvironmentArt.trees()
	var roots := EnvironmentArt.roots()
	for i in trees.size():
		var path: PackedVector2Array = roots[i].path
		var depth := 0.0
		for point in path: depth = maxf(depth,point.y-trees[i].base.y)
		check(depth >= 100 and depth <= float(trees[i].height)*2.5,"Tree/root proportions do not share a plausible scale")
		check(float(roots[i].width) <= 3.3 and path[0] == trees[i].base,"A large root dwarfs its visible trunk or has detached")
	check(roots.size() == trees.size()*4,"Root branches lost their bounded proportional budget")
	check(trees[1].harvest_site == 1 and trees[4].harvest_site == 4,"Leaf sites do not own the foreground tree crowns")
	var c := Colony.new()
	for site in c.surface_sites:
		var plant := EnvironmentArt.surface_plant(site)
		check(plant.pieces.size() == int(site.capacity),"Plant does not depict every harvestable source unit")
		check(plant.pickup == c.surface_site_position(int(site.id)),"Plant's accessible harvest point moved away from the actual ant route")
		check(EnvironmentArt.surface_visible_units(site) == int(site.remaining),"Full source has a different visual unit count")
		var full := float(site.remaining)
		site.remaining = maxf(0,full-2)
		check(EnvironmentArt.surface_visible_units(site) == maxi(0,int(full)-2),"Harvested pieces remain visible on their original plant")
		check(is_same(plant,EnvironmentArt.surface_plant(site)),"A harvest rebuilt permanent plant geometry instead of removing its actual edible units")
		site.remaining = 0
		check(EnvironmentArt.surface_visible_units(site) == 0,"An empty source retains visible edible units")
		site.remaining = minf(8,float(site.capacity))
		check(EnvironmentArt.surface_visible_units(site) == mini(8,int(site.capacity)),"Recovered stock does not restore a bounded matching set of foliage/fruit")
		for piece in plant.pieces:
			check(Vector2(piece.point).is_finite() and Rect2(plant.bounds).has_point(piece.point),"Source pieces leave their culling bounds")
		if site.kind == "leaf":
			check(plant.base == trees[1 if site.id == 1 else 4].base and plant.branches.size() == int(site.capacity),"Harvestable leaves are not connected to their actual tree branches")
		elif site.kind == "berry":
			check(plant.branches.size() >= 4,"Berries have no supporting bush")
		elif site.kind == "seed":
			check(plant.branches.size() >= 4,"Seeds have no supporting grass stalks")
	# Pixel borders are a rendering transform; saved room geometry stays exact.
	for kind in Colony.ROOM_TYPES:
		var original := NestArt.outline(kind,Vector2(240,700))
		var before := original.duplicate()
		var pixel := NestArt.pixel_edge(original)
		check(original == before and not pixel.is_empty(),"Pixel edges mutated navigation/collision geometry")
		check(not Geometry2D.triangulate_polygon(pixel).is_empty(),"Stepped chamber bank cannot be drawn")
		for point in pixel:
			check(is_equal_approx(fposmod(point.x,2),0) and is_equal_approx(fposmod(point.y,2),0),"Chamber cut-earth border is not on the two-pixel art grid")
		check(pixel == NestArt.pixel_edge(original),"Identical finished chamber generated a different pixel contour")
	for i in 240:
		NestArt.pixel_edge(NestArt.outline("NURSERY_ROOM",Vector2(i*3,700)))
	check(NestArt._pixel_edges.size() <= NestArt.PIXEL_EDGE_CACHE_LIMIT,"Pixel edge cache grows without a memory bound")
	if failures == 0:
		print("PASS: proportional attached root systems, live tree/bush/seed/fruit sources, exact visible depletion and recovery, immutable navigation shapes and bounded two-pixel cave borders")
	quit(0 if failures == 0 else 1)
