extends SceneTree
var failures := 0
var scene: Control
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point; move.global_position = point
	root.push_input(move,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point; e.global_position = point
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		root.push_input(e,true)
	await process_frame
func touch(point: Vector2,down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = point; e.index = 0; e.pressed = down
	Input.parse_input_event(e)
	await process_frame
func quest_click() -> void:
	if scene._quest_claim.visible:
		# The live objective can reveal a previously hidden claim and reflow
		# its wrapped guidance. Wait for layout, then bring the action into view.
		await process_frame
		await process_frame
		scene._quest_scroll.ensure_control_visible(scene._quest_claim)
		await process_frame
		await click(scene._quest_claim.get_global_rect().get_center()+Vector2(scene._quest_dialog.position))
	else:
		check(scene._quest_claim.disabled,"Incomplete objective offered an active claim")
	scene._process(0)
func run() -> void:
	root.size = Vector2i(480,900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene._process(0)
	await process_frame
	check(not scene._quest_dialog.visible,"Guiding quests opened an unsolicited modal")
	var entry: Rect2 = scene.quest_button.get_global_rect()
	check(scene.quest_button.is_visible_in_tree() and Rect2(0,0,480,110).encloses(entry), "Quests must stay in the top toolbar")
	check(entry.size.x >= 136 and entry.size.y >= 44 and not entry.intersects(scene.fungus_button.get_global_rect()), "Quests lost their mobile touch area")
	check(scene.labels.stat_value_1.text == "0 / 8","Population HUD does not show actual initial housing")
	check(scene.build_catalog_button.text == tr("CHOOSE_CHAMBER"), "First chamber prompt appeared before the queen settled")
	scene.colony.advance(Colony.FOUNDING_DURATION)
	scene._process(0)
	var wallet: int = scene.colony.fungus
	check(scene.build_catalog_button.text == tr("CHOOSE_FIRST_CHAMBER") and scene.labels.BUILD_HINT.text == tr("FIRST_CHAMBER_NURSERY"), "Founding did not reveal the first chamber prompt")
	scene.colony.fungus = 0
	scene._process(0)
	check(scene.labels.BUILD_HINT.text == tr("FIRST_CHAMBER_FARM"), "The first chamber prompt recommended a room the player cannot afford")
	scene.colony.fungus = wallet
	await click(scene.build_catalog_button.get_global_rect().get_center())
	check(scene._build_catalog_dialog.visible, "The first chamber prompt failed to open the existing catalog")
	await process_frame
	var nursery_card: Button = scene.build_catalog_cards.NURSERY_ROOM
	await click(nursery_card.get_global_rect().get_center() + Vector2(scene._build_catalog_dialog.position))
	check(scene.selected_room == "NURSERY_ROOM" and not scene._build_catalog_dialog.visible, "Choosing the advised chamber did not start placement")
	scene.handle_map_tap(Vector2(-140,620))
	scene._process(0)
	check(not scene.placement_preview.is_empty(),"Could not prepare a pending draft")
	check(scene.labels.status.text == tr("DRAFT_ADJUST") and scene.confirm_placement_button.visible, "The draft still asked the player to place a chamber")
	check(scene.colony.fungus == wallet and scene.colony.rooms.is_empty(), "The prompt or draft committed construction")
	await click(scene.quest_button.get_global_rect().get_center())
	await process_frame
	check(scene._quest_dialog.visible and not scene.map_input_allowed(),"Quests did not open or reserve modal input")
	check(scene.placement_preview.is_empty(),"Opening Quests retained an active draft")
	check(scene._quest_heading.text == tr("QUEST_SAFE_CHAMBER_TITLE") and scene._quest_body.text.contains("queen"),"Objective title or actionable guidance is missing")
	check(scene._quest_claim.visible and not scene._quest_claim.disabled,"Completed objective has no claim action")
	check(not scene._quest_history.visible,"Quest history obscures the current objective by default")
	await click(scene._quest_history_toggle.get_global_rect().get_center()+Vector2(scene._quest_dialog.position))
	await process_frame
	check(scene._quest_history.visible and scene._quest_scroll.get_v_scroll_bar().max_value > scene._quest_scroll.size.y,"Expanded quest history is not scrollable")
	var count: int = scene.colony.rooms.size()
	await touch(Vector2(100,450),true); await touch(Vector2(100,450),false)
	check(scene.colony.rooms.size() == count and scene.world_view._touches.is_empty(),"Quest modal leaked raw touches into the map")
	await quest_click()
	check(scene.colony.fungus == wallet+1 and scene.colony.quest_status().id == "first_worker","Claim did not grant exactly the current objective's reward")
	check(scene._quest_heading.text == tr("QUEST_FIRST_WORKER_TITLE") and scene._quest_claim.disabled,"Claim did not advance to the incomplete next objective")
	await quest_click()
	check(not scene.claim_current_quest() and scene.colony.fungus == wallet+1,"Repeated claim duplicated a reward or paid an unfinished objective")
	check(scene.fungus_button.text.contains(str(wallet+1)),"Reward did not refresh the currency HUD")
	scene.colony.workers = 1
	scene.colony.sync_agents()
	scene._process(0)
	check(not scene._quest_claim.disabled and scene._quest_bar.value == 1,"Newly achieved objective did not update while the dialog was open")
	await quest_click()
	check(scene.colony.fungus == wallet+2 and scene.colony.quest_status().id == "first_delivery","Second real achievement did not advance the guide")
	check(scene.colony.save_game("user://quests_ui.json") == OK,"Claimed rewards could not save")
	var restored := Colony.new()
	check(restored.load_game("user://quests_ui.json") and restored.fungus == wallet+2 and restored.quest_status().id == "first_delivery","Reload lost or replayed a claimed UI reward")
	scene._quest_dialog.hide()
	var capacities := [50,75,100,125,150]
	for slot in 5:
		check(scene.colony.plan_room("LIVING_ROOM",slot),"Could not prepare progressive housing")
		scene.colony.room_at(slot).progress = 1.0
		scene._process(0)
		check(scene.labels.stat_value_1.text == "1 / %d" % capacities[slot],"Population HUD kept a fixed 50-ant target")
	scene.choose_room(Colony.ROOM_TYPES.find("LIVING_ROOM")+1)
	check(scene._build_info_dialog.dialog_text.contains("150") and scene._build_info_dialog.dialog_text.contains(tr("HOUSING_MAXIMUM")),"Living chamber description does not explain current maximum housing")
	scene._build_info_dialog.hide()
	scene.colony.workers = 150
	scene.colony.sync_agents()
	for i in Colony.QUESTS.size():
		scene.colony.quest_progress[i] = int(Colony.QUESTS[i].target)
	scene.colony.quest_claimed = Colony.QUESTS.size()
	scene._process(0)
	scene.open_quests()
	check(scene._quest_heading.text == tr("QUEST_ALL_TITLE") and not scene._quest_claim.visible and scene.quest_button.text == tr("QUEST_BUTTON_COMPLETE"),"Completed guide offers another reward or has no clear final state")
	check(scene.build_catalog_button.text != tr("CHOOSE_FIRST_CHAMBER"), "First chamber prompt returned in an established nest")
	# An optional completed haul remains discoverable even after the main guide.
	scene.colony.carcasses_delivered=1
	scene._process(0)
	check(scene.quest_button.text.contains("3"),"Ready optional reward is hidden behind the completed guide")
	scene.open_quests()
	await process_frame
	await process_frame
	check(scene._quest_bonus.visible and scene._quest_bonus_claim.visible and not scene._quest_bonus_claim.disabled,"Ready optional reward did not expand into a clear claim action")
	var before_bonus: int=scene.colony.fungus
	await click(scene._quest_bonus_claim.get_global_rect().get_center()+Vector2(scene._quest_dialog.position))
	scene._process(0)
	check(scene.colony.fungus==before_bonus+3 and scene.colony.bounty_claimed,"Optional reward pointer click did not pay exactly once")
	scene.claim_bonus_quest()
	check(scene.colony.fungus==before_bonus+3,"Optional UI claim repeated the same payout")

	scene.start_new_colony()
	scene._process(0)
	check(not scene._quest_dialog.visible and scene.colony.quest_status().index == 0 and scene.colony.fungus == 12,"New colony retained old quest history or rewards")
	scene.free()
	await create_timer(0.12).timeout
	if failures == 0: print("PASS: visible quests, real modal-safe taps and claims, no duplicate rewards, live progress and wallet refresh, persisted claims, 150-adult progressive housing, completed and fresh-colony states")
	quit(0 if failures == 0 else 1)
func _initialize() -> void:
	call_deferred("run")
