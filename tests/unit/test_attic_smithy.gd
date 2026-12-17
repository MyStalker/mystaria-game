extends TestCase
## The attic smithy flow (Stalker, 2026-12-15): the workshop door, the cursor light's three looks
## (near / on / click), the default room (bed, storage, forge only), sleeping with a fade, home
## storage moves (drag, right click, shift + right click, no weight limit), and forge mode: the
## Blacksmithing menu, the selector arrow and step strip, each step played from the room, and
## the finished choice.

const ATTIC := preload("res://data/interiors/attic.tres")
const WORLD := preload("res://world/world.tscn")
## Deepest points of some traced objects (source px), from the distance maps.
const INSIDE := {
	&"smelting": Vector2(518, 245), &"casting": Vector2(1245, 450), &"forging": Vector2(1417, 733),
	&"quenching": Vector2(1432, 515), &"bed": Vector2(793, 407), &"storage": Vector2(303, 659),
}

var world: World


func _view() -> InteriorView:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	add_child(holder)
	var view := InteriorView.new()
	holder.add_child(view)
	view.size = holder.size
	view.setup(ATTIC, &"day")
	view.reduced_override = 0
	view.set_process(false)
	return view


func _move(view: InteriorView, src: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = view.to_local_point(src)
	ev.relative = Vector2(3, 0)
	view._gui_input(ev)


func _run(view: InteriorView, seconds: float, step := 1.0 / 120.0) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		view._process(step)
		t += step


## A point just outside `id`'s outline (source px), within reach.
func _near(view: InteriorView, id: StringName) -> Vector2:
	var c := view.hit.centre(id)
	var p := c
	for i in 400:
		p = c + Vector2(0, -1) * float(i)
		if view.hit.signed_distance(id, p) < -20.0:
			return p
	return p


# --- The light: near, on, click -------------------------------------------------------------------

func test_light_leans_near_and_goes_round_on_the_object() -> void:
	var view := _view()
	var near := _near(view, &"bed")
	_move(view, near)
	check_eq(view.target, &"bed", "near the bed lights it")
	_run(view, 0.3)
	check_near(view._slot_a.even, 0.0, 0.001, "near it, the light leans toward the cursor (no even glow)")
	view._push_uniforms(false)
	check_near(view._glow_mat.get_shader_parameter("even_a"), 0.0, 0.001, "the shader gets the leaning look")
	_move(view, INSIDE[&"bed"])
	_run(view, 0.06)
	check(view._slot_a.even > 0.2 and view._slot_a.even < 0.8, "easing into the round look")
	_run(view, 0.2)
	check_near(view._slot_a.even, 1.0, 0.001, "on the bed, the light runs evenly all round it, like a button")
	view._push_uniforms(false)
	check_near(view._glow_mat.get_shader_parameter("even_a"), 1.0, 0.001, "the shader gets the round look")
	_move(view, near)
	_run(view, 0.3)
	check_near(view._slot_a.even, 0.0, 0.001, "and back to leaning when the cursor leaves it")
	view.focus_object(&"storage")
	_run(view, 0.3)
	check_near(view._slot_a.even, 1.0, 0.001, "keyboard focus reads as the round, button-like glow")
	view.get_parent().queue_free()


func test_click_pulses_the_light() -> void:
	var view := _view()
	_move(view, INSIDE[&"forging"])
	_run(view, 0.2)
	check_near(view._slot_a.pulse, 0.0, 0.001, "no pulse before the click")
	check(view.activate(&"forging"), "click")
	_run(view, 0.05)
	var early: float = view._slot_a.pulse
	check(early > 0.0, "the pulse starts on the click")
	view._push_uniforms(false)
	check(view._glow_mat.get_shader_parameter("pulse_a") > 0.0, "and reaches the shader")
	_run(view, 0.15)
	check(view._slot_a.pulse > early, "the ring runs outward over the beat")
	_run(view, 0.4)
	check_near(view._slot_a.pulse, 0.0, 0.001, "one pulse, then it ends")
	view.get_parent().queue_free()
	# Reduced effects: no swell or ring, the steady brighter outline instead.
	var calm := _view()
	calm.reduced_override = 1
	calm.activate(&"forging")
	_run(calm, 0.05)
	calm._push_uniforms(true)
	check_near(calm._glow_mat.get_shader_parameter("pulse_a"), 0.0, 0.001, "reduced effects: no pulse")
	check(calm._glow_mat.get_shader_parameter("reduced"), "the static thin outline instead")
	calm.get_parent().queue_free()


# --- The default room ------------------------------------------------------------------------------

func _attic() -> AtticScreen:
	var attic := AtticScreen.new()
	add_child(attic)
	attic.size = Vector2(1920, 1080)
	attic.view.size = attic.size
	attic.view.set_process(false)
	return attic


func test_trapdoor_leaves_the_attic() -> void:
	var attic := _attic()
	await get_tree().process_frame
	var left := []
	attic.leave_requested.connect(func() -> void: left.append(true))
	attic.view.activated.emit(&"exit")
	check_eq(left.size(), 1, "clicking the trapdoor leaves the attic")


func test_chest_and_furnace_glow_through_the_props_in_front() -> void:
	var attic := _attic()
	await get_tree().process_frame
	var def := attic.view.def
	for id in [&"storage", &"smelting"]:
		var h := def.hotspot(id)
		check(h.glow_through, "%s glows over the props in front of it" % id)
		check(ResourceLoader.exists(h.glow_sdf_path(&"day")), "%s has a full-outline glow map" % id)
		check(h.glow_sdf_path(&"night") != h.sdf_path(&"night"), "%s glow is not the click outline" % id)
	_move(attic.view, INSIDE[&"storage"])
	attic.view._process(0.3)
	check_eq(attic.view.target, &"storage", "the chest is lit")
	check_eq(attic.view.occluding_from(), -1, "nothing is drawn over the chest's glow")


func test_room_lights_only_bed_storage_and_forge() -> void:
	var attic := _attic()
	await get_tree().process_frame
	var view := attic.view
	check_eq(attic.stage, AtticScreen.Stage.ROOM, "the default room")
	for id in [&"bed", &"storage", &"smelting", &"exit"]:
		check(view.is_eligible(id), "%s responds" % id)
	for id in [&"casting", &"forging", &"quenching"]:
		check(not view.is_eligible(id), "%s does not" % id)
	# The table's right half: its left edge is now beside the bed's far foot post (Morrie's
	# four-post bed, Dec 17), where the bed lights by proximity.
	_move(view, Vector2(1360, 410))
	check_eq(view.target, &"", "hovering the casting table lights nothing")
	_move(view, INSIDE[&"smelting"])
	check_eq(view.caption_text()[0], "Forge", "the furnace is the forge")
	var asked := []
	attic.smithing_menu_requested.connect(func() -> void: asked.append(true))
	view.activated.emit(&"smelting")
	check_eq(asked.size(), 1, "the forge asks for the Blacksmithing menu")
	check_eq(attic.stage, AtticScreen.Stage.MENU, "smithing mode")
	check(not view.is_eligible(&"bed") and not view.is_eligible(&"storage"), "the bed and storage are disabled")
	check(attic.overlay_open(), "the room waits under the menu")
	attic.exit_forge()
	check(view.is_eligible(&"bed") and view.is_eligible(&"storage"), "Exit enables them again")
	attic.queue_free()


# --- In the world ----------------------------------------------------------------------------------

func _world() -> CraftingFeature:
	CraftingFeature.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	CraftSettings.persist = false
	CraftMinigames.force_stand_in = true
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await get_tree().process_frame
	await get_tree().process_frame
	return world.features.get_node(^"Crafting")


func _done() -> void:
	CraftMinigames.force_stand_in = false
	world.queue_free()
	await get_tree().process_frame
	CraftingFeature.reset_persistent()


func test_door_with_anvil_sign_leads_into_the_room() -> void:
	var feature: CraftingFeature = await _world()
	check(feature.door != null and feature.door.is_inside_tree(), "the workshop door stands in the world")
	check_eq(feature.door.get_parent(), world.get_node(^"Props"), "with the other props by Rascal's home")
	check(WorkshopDoorProp.anvil_outline().size() >= 8, "an anvil sign hangs over it")
	world.rascal.global_position = feature.door.global_position + Vector2(0, Grid.TILE_SIZE)
	await get_tree().process_frame
	feature._process(0.016)
	check(feature.door.highlighted, "it lights when Rascal stands at it")
	var e := InputEventAction.new()
	e.action = &"interact"
	e.pressed = true
	feature._unhandled_input(e)
	check(feature.in_attic(), "E goes through into the attic")
	check_eq(feature.attic.stage, AtticScreen.Stage.ROOM, "his default room")
	check(world.context.hud.interior_mode(), "the HUD folds away over the room")
	feature.attic.view.back_requested.emit()
	check(not feature.in_attic(), "Esc leaves through the door")
	check(world.rascal.input_enabled, "and Rascal walks again")
	await _done()


func test_bed_sleeps_with_a_fade_to_black_and_back() -> void:
	var feature: CraftingFeature = await _world()
	feature.open_attic()
	var attic := feature.attic
	var survival := get_tree().get_first_node_in_group(&"player_stats")
	survival.stats.mana = 1.0
	attic.view.activated.emit(&"bed")
	check_eq(attic.stage, AtticScreen.Stage.SLEEPING, "the bed sleeps at once, no panel")
	check(attic.overlay_open(), "the room waits while asleep")
	var l := attic.sleep_lengths()
	attic.advance_sleep(l.x * 0.5)
	check(attic.sleep_darkness() > 0.3 and attic.sleep_darkness() < 0.7, "fading to black")
	check_eq(survival.stats.mana, 1.0, "the rest comes at the darkest point")
	attic.advance_sleep(l.x * 0.5 + 0.01)
	check_near(attic.sleep_darkness(), 1.0, 0.001, "black")
	check(survival.stats.mana > 1.0, "survival's home rest ran")
	check(survival.rest_message_time > 0.0, "and survival's own line says what it did (shown once, by its HUD)")
	attic.advance_sleep(l.y + l.z * 0.5)
	check(attic.sleep_darkness() > 0.0 and attic.sleep_darkness() < 1.0, "fading back")
	attic.advance_sleep(l.z)
	check_eq(attic.sleep_darkness(), 0.0, "awake")
	check_eq(attic.stage, AtticScreen.Stage.ROOM, "back in the room")
	attic.view.reduced_override = 1
	check(attic.sleep_lengths().x < l.x, "reduced effects: a shorter fade")
	await _done()


func test_storage_moves_by_right_click_shift_and_drag_with_no_weight_limit() -> void:
	var feature: CraftingFeature = await _world()
	feature.open_attic()
	var attic := feature.attic
	var pack := world.context.inventory
	var rack := CraftingFeature.workshop().rack
	var ore := CraftItems.variant(&"iron_ore", CraftGrade.NONE)
	pack.add(ore, 10)
	attic.view.activated.emit(&"storage")
	var win := attic.storage_window
	check(win.visible, "the chest opens home storage")
	check(attic.overlay_open(), "over the room")
	var at := -1
	for i in pack.capacity:
		if pack.slots[i] != null and pack.slots[i].item == ore:
			at = i
	var load_before := pack.weight()
	# Right click through the slot itself: one ore.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	(win.pack_buttons[at] as UiItemSlot).gui_input.emit(click)
	check_eq(rack.count(ore), 1, "right click puts one in storage")
	check_eq(pack.count(ore), 9, "and leaves the rest")
	check(pack.weight() < load_before, "what is in storage no longer weighs on Rascal")
	# Shift + right click: the whole stack.
	var shift := click.duplicate() as InputEventMouseButton
	shift.shift_pressed = true
	(win.pack_buttons[at] as UiItemSlot).gui_input.emit(shift)
	check_eq(rack.count(ore), 10, "shift + right click moves the stack")
	check_eq(pack.count(ore), 0, "none left in the pack")
	# And back: one, then the rest.
	var r := -1
	for i in rack.capacity:
		if rack.slots[i] != null and rack.slots[i].item == ore:
			r = i
	check_eq(win.right_click(rack, r, false), 1, "right click takes one into the pack")
	check_eq(win.right_click(rack, r, true), 9, "shift + right click takes the stack")
	# Drag both ways.
	at = -1
	for i in pack.capacity:
		if pack.slots[i] != null and pack.slots[i].item == ore:
			at = i
	var to_rack := ItemDragData.from_slot(&"pack", pack, at)
	var free_rack := rack.slots.find(null)
	check(win._can_drop(to_rack, rack, free_rack), "a stack drags into storage")
	win._drop(to_rack, rack, free_rack)
	check_eq(rack.count(ore), 10, "dropped in storage")
	var back := ItemDragData.from_slot(&"rack", rack, free_rack)
	var free_pack := pack.slots.find(null)
	win._drop(back, pack, free_pack)
	check_eq(pack.count(ore), 10, "and dragged back")
	# No weight limit: far more than Rascal could carry still goes in.
	var heavy := CraftItems.variant(&"iron_ore", CraftGrade.NONE)
	var lots := 0
	for i in 6:
		lots += 50 - rack.add(heavy, 50)
	check(lots >= 300 and rack.count(heavy) >= 300, "storage holds %d ore: no weight limit, only slots" % rack.count(heavy))
	win.refresh()
	check(win._rack_title.text.contains("no weight limit"), "and says so")
	await _done()


func test_practice_leaves_the_menu_for_the_station() -> void:
	var feature: CraftingFeature = await _world()
	feature.open_attic()
	var attic := feature.attic
	var view := attic.view
	view.activated.emit(&"smelting")
	check(feature.is_open(), "the forge opens the Blacksmithing menu")
	# Practice the pickaxe's forging step: the menu closes, the arrow points at the anvil.
	feature.screen._start_practice(&"boughsteel_pickaxe", &"forge")
	check(not feature.is_open(), "choosing Practice closes the menu")
	check_eq(attic.stage, AtticScreen.Stage.PRACTICE, "practising in the room")
	check_eq(attic.work_target, &"forging", "the arrow points at the anvil")
	check(attic.forge.arrow.visible, "the selector arrow shows")
	check_eq(view.eligible, [&"forging"] as Array[StringName], "only that station responds")
	check(attic._hint.visible and attic._hint.text.contains("Practice"), "the hint says what to click")
	# Clicking the station plays the step as practice.
	view.activated.emit(&"forging")
	check(feature.is_open(), "clicking the station plays the step")
	check_eq(attic.stage, AtticScreen.Stage.PLAYING, "the room waits under the minigame")
	check_eq(feature.screen.mode, CraftScreen.Mode.PRACTICE, "as practice")
	var game := feature.screen._minigame as CraftStandInMinigame
	check(game != null and game.context.practice, "in practice mode")
	if game != null:
		game.submit()
		await get_tree().process_frame
		await get_tree().process_frame
	# Done: back to the menu.
	feature.screen._close_practice()
	check(feature.is_open(), "Done shows the menu again")
	check_eq(attic.stage, AtticScreen.Stage.MENU, "the room waits under the menu")
	# Esc while practising goes back to the menu too.
	feature.screen._start_practice(&"boughsteel_pickaxe", &"forge")
	view.back_requested.emit()
	check(feature.is_open(), "Esc at the station goes back to the menu")
	check_eq(attic.stage, AtticScreen.Stage.MENU, "and the room waits under it")
	await _done()


func test_forge_mode_arrow_strip_steps_and_finished_choice() -> void:
	var feature: CraftingFeature = await _world()
	for item in [[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]]:
		CraftItems.add(world.context.inventory, item[0], item[1])
	feature.open_attic()
	var attic := feature.attic
	var view := attic.view
	# The forge: the Blacksmithing menu over the room.
	view.activated.emit(&"smelting")
	check(feature.is_open(), "the forge opens the Blacksmithing menu")
	check(feature.screen.plays_in_room, "as the room's menu")
	check_eq(feature.screen.mode, CraftScreen.Mode.HOME, "on the catalogue and recipe")
	check(not view.is_eligible(&"bed") and not view.is_eligible(&"storage"), "bed and storage disabled")
	# Esc in the menu: back to the room.
	feature.close_screen()
	check(not feature.is_open(), "Esc closes the menu")
	check_eq(attic.stage, AtticScreen.Stage.ROOM, "back in the default room")
	check(view.is_eligible(&"bed"), "bed enabled again")
	view.activated.emit(&"smelting")
	# Choose what to make: the run comes back to the room.
	feature.screen._on_craft(&"boughsteel_pickaxe", 1)
	check(not feature.is_open(), "choosing hands the run to the room")
	check_eq(attic.stage, AtticScreen.Stage.WORK, "working in the room")
	var chips := attic.forge.strip.chip_states()
	check_eq(chips.map(func(c: Dictionary) -> String: return c.name), ["Alloy", "Smelt", "Cast", "Forge", "Quench", "Assemble"], "the strip shows every step")
	check(chips[0].current and chips[0].letter == "", "the first is next, no grade yet")
	check_eq(attic.work_target, &"smelting", "the arrow points at the furnace for alloying")
	check(attic.forge.arrow.visible, "the selector arrow shows")
	var tip := attic.forge.arrow.tip
	var b := view.hit.bounds(&"smelting")
	var lo := view.to_local_point(b.position)
	var hi := view.to_local_point(b.end)
	check(tip.x >= lo.x and tip.x <= hi.x, "over the furnace (%s)" % tip)
	check_eq(view.eligible, [&"smelting"] as Array[StringName], "only that station responds")
	check(not view.activate(&"bed"), "the bed does nothing while crafting")
	check(attic.forge.step_card.visible, "the step card says what to click")
	check(view.caption_top > attic.forge.strip_bottom(), "the caption sits under the strip")
	# Play every step from the room.
	var expected := [&"smelting", &"smelting", &"casting", &"forging", &"quenching", &"forging"]
	var scores := [[1.0, 1.0], [0.8, 0.8], [1.0, 1.0], [0.8, 0.8], [1.0, 1.0], [1.0, 1.0]]
	for i in expected.size():
		check_eq(attic.work_target, expected[i], "step %d: the arrow is on the %s" % [i + 1, expected[i]])
		view.activated.emit(attic.work_target)
		check(feature.is_open(), "step %d: clicking the station plays it" % [i + 1])
		check_eq(attic.stage, AtticScreen.Stage.PLAYING, "the room waits under the minigame")
		var game := feature.screen._minigame as CraftStandInMinigame
		if game == null:
			failures.append("no minigame for step %d" % [i + 1])
			break
		game.speed_value = scores[i][0]
		game.precision_value = scores[i][1]
		game.submit()
		await get_tree().process_frame
		await get_tree().process_frame
		check(not feature.is_open(), "step %d: back to the room" % [i + 1])
		var chip: Dictionary = attic.forge.strip.chip_states()[i]
		check(chip.letter != "", "step %d: its chip shows its grade (%s)" % [i + 1, chip.letter])
		check(chip.colour != feature.session.rules.grades.colour_pending.darkened(0.45), "and changed colour")
	check_eq(attic.stage, AtticScreen.Stage.FINISHED, "the item is made")
	check(attic.forge.finished_showing(), "the finished card shows")
	check(CraftItems.count(world.context.inventory, &"boughsteel_pickaxe") == 1, "the pickaxe is in Rascal's pack")
	check(not view.is_eligible(&"bed"), "the room waits for the choice")
	# Continue crafting: the menu again.
	attic.forge.continue_button.pressed.emit()
	check(feature.is_open() and feature.screen.mode == CraftScreen.Mode.HOME, "Continue crafting goes back to the Blacksmithing menu")
	# Pick a run, then Esc in the room stops it at a safe point.
	feature.screen._on_craft(&"boughsteel_pickaxe", 1)
	check_eq(attic.stage, AtticScreen.Stage.WORK, "a new run in the room")
	view.back_requested.emit()
	check(feature.is_open(), "Esc stops at a safe point and goes back to the menu")
	feature.close_screen()
	check_eq(attic.stage, AtticScreen.Stage.ROOM, "and Esc in the menu is the room")
	await _done()


func test_finished_exit_and_escape() -> void:
	var feature: CraftingFeature = await _world()
	for item in [[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]]:
		CraftItems.add(world.context.inventory, item[0], item[1])
	feature.open_attic()
	var attic := feature.attic
	attic.view.activated.emit(&"smelting")
	feature.screen._on_craft(&"boughsteel_pickaxe", 1)
	# Give the first step up: the run fails, the finished card says where.
	attic.view.activated.emit(attic.work_target)
	feature.screen._on_give_up()
	check_eq(attic.stage, AtticScreen.Stage.FINISHED, "giving up ends the run")
	check(attic.forge.strip.chip_states()[0].letter == "F", "the strip shows the F")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	attic.forge._unhandled_input(esc)
	check_eq(attic.stage, AtticScreen.Stage.ROOM, "Esc on the finished card is Exit")
	check(attic.view.is_eligible(&"bed") and attic.view.is_eligible(&"storage"), "with bed and storage back")
	check(not attic.forge.strip.visible, "no smithing left showing")
	await _done()


func test_hotspot_for_each_operation() -> void:
	var step := CraftStepDef.new()
	for row in [[&"smelt", &"furnace", &"smelting"], [&"alloy", &"furnace", &"smelting"], [&"cast", &"casting_bench", &"casting"],
			[&"forge", &"forge", &"forging"], [&"quench", &"forge", &"quenching"], [&"assemble", &"workbench", &"forging"],
			[&"carve", &"workbench", &"forging"]]:
		step.operation = row[0]
		step.station = row[1]
		check_eq(AtticScreen.hotspot_for(step), row[2], "%s at the %s" % [row[0], row[2]])
