class_name OfflineProgress
extends RefCounted

# Away time is real elapsed time at 1x, independent of the last visible speed.
# A saved pause freezes it. Claiming the stamp before simulation makes duplicate
# resume/visibility notifications harmless; the caller persists the new save.
const MAX_SECONDS := 300.0
const CHUNK_SECONDS := 1.0

static func stamp(colony: Colony, now: float, paused: bool) -> void:
	if not is_finite(now) or now <= 0:
		return
	colony.saved_at = now
	colony.saved_paused = paused

static func apply(colony: Colony, now: float) -> Dictionary:
	var result := {
		"seconds": 0.0,
		"food_delta": 0.0,
		"workers_delta": 0,
		"eggs_delta": 0,
		"capped": false,
		"paused": colony.saved_paused,
	}
	if not is_finite(now) or now <= 0:
		return result
	var old_stamp := colony.saved_at
	var was_paused := colony.saved_paused
	# Consume the entire absence, including any duration over the cap. A later
	# load must not repeatedly claim the remainder of the same absence.
	stamp(colony, now, was_paused)
	if not is_finite(old_stamp) or old_stamp <= 0 or old_stamp >= now or was_paused:
		return result
	var absence := now - old_stamp
	var duration := minf(absence, MAX_SECONDS)
	result.capped = absence > MAX_SECONDS
	var food_before := colony.food
	var workers_before := colony.workers
	var eggs_before := colony.count_stage(0)
	var left_at := colony.elapsed
	var was_away := colony.away_mode
	colony.away_mode = true
	var remaining := duration
	while remaining > 0.000001:
		var chunk := minf(CHUNK_SECONDS, remaining)
		colony.advance(chunk * Colony.BASE_TEMPO)
		remaining = maxf(0.0, remaining - chunk)
	# Suppressed danger cannot become an immediate lethal backlog on resume.
	# Conditions may still be poor; the fresh recovery window lets the player
	# react to the visible warning before any online starvation/contact damage.
	colony.finish_away_progress(left_at)
	colony.away_mode = was_away
	result.seconds = duration
	result.food_delta = colony.food - food_before
	result.workers_delta = colony.workers - workers_before
	result.eggs_delta = colony.count_stage(0) - eggs_before
	return result
