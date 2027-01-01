extends SceneTree

# The worker pass answers "how many ants do X?" from a running tally. Compare it
# with a full scan at every idle assignment, where a stale tally would misassign.
class CheckedColony extends Colony:
	var checks := 0
	func _assign_idle(agent: Dictionary) -> void:
		for phases in [["processing"], ["cleaning"], ["tending_stock"], ["mining_outbound", "mining_collect"]]:
			var scanned := 0
			for other in agents:
				scanned += int(other.phase in phases)
			if _task_count(phases) != scanned:
				push_error("Stale phase tally for %s" % str(phases))
			checks += 1
		super._assign_idle(agent)

func _initialize() -> void:
	var c := CheckedColony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	for i in 3:
		assert(c.plan_room(["PANTRY_ROOM", "PROCESSING_ROOM", "REFUSE_ROOM"][i], i))
		c.rooms[i].progress = 1.0
	c.workers = 60
	c.food = 40.0
	c.raw_protein = 18.0
	c.waste = 5.0
	var seen := {}
	for i in 400:
		c.tick()
		# Nothing cached may outlive the pass: UI and planning read live state.
		assert(c._phase_tally.is_empty() and not c._topology_frozen)
		for agent in c.agents:
			seen[agent.phase] = true
	assert(c.checks > 1000)
	for phase in ["processing", "cleaning", "tending_stock", "outbound"]:
		assert(seen.has(phase), phase)
	# A room opened after a pass must be visible to routing straight away.
	var revision := c.topology_revision
	c.rooms[2].progress = 0.5
	assert(c.topology_revision != revision)
	print("PASS: worker pass tally matches full scans and releases its caches")
	quit()
