extends TestCase
## Illustrated interiors (features/interiors/) and Rascal's attic: the hit rules, the layout
## contract, the click -> flare -> transition timing, cancel, reduced effects, keyboard focus,
## and the attic's routes in the running world. The art handoff's acceptance checks that need
## eyes (glow spill, alignment at game scale) are covered by tests/capture_attic.tscn.

const ATTIC := preload("res://data/interiors/attic.tres")
const WORLD := preload("res://world/world.tscn")
const IDS: Array[StringName] = [&"smelting", &"casting", &"forging", &"quenching", &"bed", &"storage", &"exit"]

## Deepest points of each traced object (source px), from the distance maps.
const INSIDE := {
	&"smelting": Vector2(518, 245), &"casting": Vector2(1376, 419), &"forging": Vector2(1417, 733),
	&"quenching": Vector2(1432, 515), &"bed": Vector2(793, 407), &"storage": Vector2(303, 659),
	&"exit": Vector2(827, 785),
}


func _map(variant: StringName = &"day") -> InteriorHitMap:
	return InteriorHitMap.load_variant(ATTIC, variant)


func _view(view_size := Vector2(1920, 1080), variant: StringName = &"day") -> InteriorView:
	var holder := Control.new()
	holder.size = view_size
	add_child(holder)
	var view := InteriorView.new()
	holder.add_child(view)
	view.size = view_size
	view.setup(ATTIC, variant)
	view.reduced_override = 0
	view.set_process(false)  # the test drives time
	return view


func _move(view: InteriorView, src: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = view.to_local_point(src)
	ev.relative = Vector2(3, 0)
	view._gui_input(ev)


func _click(view: InteriorView, src: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = view.to_local_point(src)
	ev.button_index = button
	ev.pressed = true
	view._gui_input(ev)


func _run(view: InteriorView, seconds: float, step := 1.0 / 120.0) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		view._process(step)
		t += step


# --- The definition and the art contract ---------------------------------------------------------

func test_attic_definition_matches_the_art_pack() -> void:
	check_eq(ATTIC.source_size, Vector2i(1670, 942), "the painted canvas size")
	check_eq(ATTIC.variants(), [&"day", &"night"] as Array[StringName], "day and night art")
	var ids: Array[StringName] = []
	for h in ATTIC.hotspots:
		ids.append(h.id)
		for v in [&"day", &"night"]:
			check(ResourceLoader.exists(h.mask_path(v)), "%s has a %s mask" % [h.id, v])
			check(ResourceLoader.exists(h.sdf_path(v)), "%s has a %s distance map" % [h.id, v])
	check_eq(ids.size(), 7, "seven usable things")
	for id in IDS:
		check(ids.has(id), "%s is a hotspot" % id)
	check(ATTIC.hotspot(&"lantern") == null and ATTIC.hotspot(&"mirror") == null, "the lantern and the mirror are not clickable")
	for v in [&"day", &"night"]:
		var tex := load(ATTIC.art[v]) as Texture2D
		check_eq(Vector2i(tex.get_size()), ATTIC.source_size, "%s art keeps its native size" % v)
	var cfg := ATTIC.glow_config()
	check_near(cfg.activation_px, 100.0, 0.01, "approved activation reach")
	check_near(cfg.falloff_px, 140.0, 0.01, "approved directional falloff")
	check(cfg.rim_px >= 2.0 and cfg.rim_px <= 3.0, "rim 2-3 px")
	check(cfg.glow_px >= 12.0 and cfg.glow_px <= 24.0, "soft outer glow 12-24 px")
	check_near(cfg.fade_in_seconds, 0.12, 0.001, "fade in 120 ms")
	check_near(cfg.fade_out_seconds, 0.18, 0.001, "fade out 180 ms")
	check_near(cfg.flare_seconds, 0.2, 0.001, "flare about 200 ms")
	check_near(cfg.transition_seconds, 0.3, 0.001, "transition about 300 ms")


func test_art_rect_covers_16_9_and_letterboxes_other_shapes() -> void:
	for view_size in [Vector2(1920, 1080), Vector2(1280, 720)]:
		var r := ATTIC.art_rect(view_size)
		check(r.size.x >= view_size.x - 0.5 and r.size.y >= view_size.y - 0.5, "%s: the art fills the view" % view_size)
		check_near(r.size.x / r.size.y, 1670.0 / 942.0, 0.001, "%s: one scale for both axes (no stretch)" % view_size)
		check(r.position.y > -3.0 * view_size.y / 1080.0, "%s: at most a couple of pixels are cropped" % view_size)
	# A 4:3 window (the game's canvas expands to 1920 x 1440): contain, nothing clickable cut off.
	var tall := ATTIC.art_rect(Vector2(1920, 1440))
	check(tall.position.x >= -0.5 and tall.end.x <= 1920.5 and tall.position.y > 0.0, "4:3 letterboxes instead of cropping the chest and the anvil")


func test_masks_and_distance_maps_agree() -> void:
	for v in [&"day", &"night"]:
		var map := _map(v)
		check_eq(map.ids().size(), 7, "%s: every hotspot loaded" % v)
		for id in IDS:
			var p: Vector2 = INSIDE[id]
			check(map.is_inside(id, p), "%s %s: its deepest point is on the mask" % [v, id])
			check(map.signed_distance(id, p) > 30.0, "%s %s: and deep inside by the distance map" % [v, id])
			var b := map.bounds(id)
			check(b.has_point(map.centre(id)), "%s %s: its centre is inside its bounds" % [v, id])
			# Just outside the bounding box: negative distance.
			check(map.signed_distance(id, b.position - Vector2(6, 6)) < 0.0, "%s %s: outside is negative" % [v, id])


# --- Picking ---------------------------------------------------------------------------------------

func test_direct_hit_wins_and_nothing_far_away_lights() -> void:
	var map := _map()
	for id in IDS:
		check_eq(map.pick(INSIDE[id], 87.0), id, "a click on the %s picks it" % id)
		# Direct hit beats a closer outline of a lit neighbour.
		check_eq(map.pick(INSIDE[id], 87.0, &"bed" if id != &"bed" else &"exit", 12.0), id, "a direct hit on %s beats the lit neighbour" % id)
	check_eq(map.pick(Vector2(800, 150), 87.0), &"", "the lantern lights nothing (not a control)")
	check_eq(map.pick(Vector2(1790, 300), 87.0), &"", "nor does the mirror")
	check_eq(map.pick(Vector2(1130, 880), 87.0), &"", "nor the middle of the rug")


func test_nearest_outline_within_reach() -> void:
	var map := _map()
	# Near the casting table's edge, outside it, with the barrel further away.
	check_eq(map.pick(Vector2(1346, 461), 87.0), &"casting", "the nearest outline is chosen")
	# Past the distance map's 64 px range the exact outline distance takes over.
	var b := map.bounds(&"storage")
	var far := Vector2(b.end.x + 75.0, b.get_center().y + 120.0)
	var d := -map.signed_distance(&"storage", far)
	check(d > 64.0, "a point beyond the distance map's range (%.0f px)" % d)
	check_eq(map.pick(far, d + 5.0), &"storage", "is still found by the exact query")
	check_eq(map.pick(far, d - 5.0), &"", "and only within reach")


func test_hysteresis_keeps_the_lit_neighbour() -> void:
	var map := _map()
	var seam := Vector2(1466, 442)  # 2 px from the table, 12 px from the barrel
	check_eq(map.pick(seam, 87.0, &"quenching", 12.0), &"quenching", "the lit barrel stays lit near the seam")
	check_eq(map.pick(seam, 87.0, &"quenching", 4.0), &"casting", "until the table is clearly closer")
	var seam2 := Vector2(697, 462)  # bed / furnace
	check_eq(map.pick(seam2, 87.0), &"smelting", "furnace nearest at the bed seam")
	check_eq(map.pick(seam2, 87.0, &"bed", 12.0), &"bed", "but a lit bed holds")


func test_eligible_limits_the_choice() -> void:
	var map := _map()
	check_eq(map.pick(INSIDE[&"forging"], 87.0, &"", 0.0, [&"bed", &"exit"]), &"", "an ineligible anvil never lights")
	check_eq(map.pick(Vector2(1346, 461), 87.0, &"", 0.0, [&"quenching"]), &"quenching", "an eligible neighbour is chosen instead")


func test_narrow_and_occluded_features() -> void:
	var map := _map()
	check_eq(map.pick(Vector2(952, 751), 87.0), &"exit", "the trapdoor's thin edge is clickable")
	# The barrel's visible right side beside the anvil, and the anvil in front of it.
	check_eq(map.pick(Vector2(1520, 670), 87.0), &"quenching", "the barrel's visible side")
	check_eq(map.pick(Vector2(1400, 690), 87.0), &"forging", "the anvil in front of the barrel")


func test_night_masks_follow_the_night_art() -> void:
	var day := _map(&"day")
	var night := _map(&"night")
	for id in IDS:
		check(day.bounds(id).position.distance_to(night.bounds(id).position) < 8.0, "%s: night trace within a few px of day" % id)
		check_eq(night.pick(INSIDE[id], 87.0), id, "%s picks at night too" % id)


# --- The view ----------------------------------------------------------------------------------------

func test_hover_fades_in_and_out() -> void:
	var view := _view()
	_move(view, INSIDE[&"bed"])
	check_eq(view.target, &"bed", "hovering the bed lights it")
	_run(view, 0.06)
	check(view._slot_a.amount > 0.3 and view._slot_a.amount < 0.7, "halfway through the 120 ms fade in")
	_run(view, 0.08)
	check_near(view._slot_a.amount, 1.0, 0.001, "fully lit after 120 ms")
	_move(view, Vector2(800, 150))
	check_eq(view.target, &"", "moving to the lantern clears it")
	check_near(view._slot_b.amount, 1.0, 0.001, "the bed fades out from full")
	_run(view, 0.09)
	check(view._slot_b.amount > 0.3 and view._slot_b.amount < 0.7, "halfway through the 180 ms fade out")
	_run(view, 0.1)
	check_near(view._slot_b.amount, 0.0, 0.001, "gone after 180 ms")
	view.get_parent().queue_free()


func test_click_flares_then_transitions_once() -> void:
	var view := _view()
	var fired: Array[StringName] = []
	view.activated.connect(func(id: StringName) -> void: fired.append(id))
	_move(view, INSIDE[&"forging"])
	_click(view, INSIDE[&"forging"])
	check_eq(view.state, InteriorView.State.FLARE, "a click starts the flare")
	check_near(view._slot_a.amount, 1.0, 0.001, "the chosen object at full strength")
	_click(view, INSIDE[&"bed"])
	_click(view, INSIDE[&"forging"])
	check_eq(view.pending(), &"forging", "further clicks change nothing (no double activation)")
	_run(view, 0.19)
	check_eq(view.state, InteriorView.State.FLARE, "still flaring at 190 ms")
	check(view._slot_a.flare > 0.6, "the whole silhouette is lit")
	_run(view, 0.02)
	check_eq(view.state, InteriorView.State.TRANSITION, "then the transition")
	_run(view, 0.15)
	check(view._fade.modulate.a > 0.4 and view._fade.modulate.a < 0.6, "halfway dark at 150 ms")
	check(fired.is_empty(), "nothing opens before the transition ends")
	_run(view, 0.16)
	check_eq(fired, [&"forging"] as Array[StringName], "the destination opens once, after about 500 ms")
	_run(view, 1.0)
	check_eq(fired.size(), 1, "and only once")
	check_eq(view.state, InteriorView.State.IDLE, "the view is ready again")
	view.get_parent().queue_free()


func test_overlay_destinations_do_not_fade_to_dark() -> void:
	var view := _view()
	view.transitions[&"storage"] = InteriorView.Transition.NONE
	view.activate(&"storage")
	_run(view, 0.35)
	check_near(view._fade.modulate.a, 0.0, 0.001, "the chest's pack opens over the room, no fade")
	view.get_parent().queue_free()


func test_cancel_during_flare_or_transition() -> void:
	var view := _view()
	var fired := []
	var cancelled := []
	view.activated.connect(func(id: StringName) -> void: fired.append(id))
	view.activation_cancelled.connect(func(id: StringName) -> void: cancelled.append(id))
	view.activate(&"smelting")
	_run(view, 0.1)
	_click(view, INSIDE[&"smelting"], MOUSE_BUTTON_RIGHT)
	check_eq(cancelled, [&"smelting"], "right click cancels the flare")
	_run(view, 1.0)
	check(fired.is_empty(), "and nothing opens")
	check_eq(view.state, InteriorView.State.IDLE, "back to idle")
	view.activate(&"casting")
	_run(view, 0.3)
	check_eq(view.state, InteriorView.State.TRANSITION, "in the transition")
	check(view.cancel_activation(), "Esc / B cancels the transition too")
	_run(view, 0.5)
	check(fired.is_empty(), "nothing opened")
	check_near(view._fade.modulate.a, 0.0, 0.001, "the room is visible again")
	check(not view.cancel_activation(), "nothing left to cancel")
	view.get_parent().queue_free()


func test_reduced_effects() -> void:
	var view := _view()
	view.reduced_override = 1
	var fired := []
	view.activated.connect(func(id: StringName) -> void: fired.append(id))
	_move(view, INSIDE[&"storage"])
	_run(view, 0.05)
	check_near(view._slot_a.amount, 1.0, 0.001, "near-instant fade in")
	view._push_uniforms(true)
	check(view._glow_mat.get_shader_parameter("reduced"), "the shader draws a static thin outline")
	view.activate(&"storage")
	_run(view, 0.2)
	check_eq(fired.size(), 1, "a short flare and transition")
	view.get_parent().queue_free()
	AccessibilitySettings.reset()
	check(not AccessibilitySettings.reduced_effects(), "off by default")
	AccessibilitySettings.set_reduced_effects(true)
	check(AccessibilitySettings.reduced_effects(), "the pause menu switch turns it on")
	AccessibilitySettings.reset()


func test_keyboard_focus_and_accept() -> void:
	var view := _view()
	var fired := []
	view.activated.connect(func(id: StringName) -> void: fired.append(id))
	var order := view.focus_order()
	check_eq(order, [&"storage", &"smelting", &"exit", &"bed", &"casting", &"quenching", &"forging"] as Array[StringName], "left to right focus order")
	var right := InputEventAction.new()
	right.action = &"ui_right"
	right.pressed = true
	view._unhandled_input(right)
	check_eq(view.target, &"storage", "the first arrow press focuses the first object")
	check(view.keyboard_focus, "lit from its centre")
	view._unhandled_input(right)
	check(view.target != &"storage" and view.target != &"", "right moves to a neighbour")
	view.focus_object(&"bed")
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	view._unhandled_input(down)
	check_eq(view.target, &"exit", "down from the bed is the trapdoor")
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	view._unhandled_input(accept)
	check_eq(view.pending(), &"exit", "Enter uses the focused object")
	_run(view, 0.6)
	check_eq(fired, [&"exit"], "and it opens")
	view.input_locked = true
	view.focus_object(&"bed")
	view._unhandled_input(accept)
	check_eq(view.pending(), &"", "a locked view (a screen is open over it) ignores input")
	view.get_parent().queue_free()


func test_variant_switch_swaps_art_and_masks_together() -> void:
	var view := _view()
	view.set_variant(&"night")
	check_eq(view.variant, &"night", "night selected")
	check(view._art.resource_path.ends_with("night/background.png"), "night art")
	check(view._sdf_tex[&"forging"].resource_path.contains("/night/"), "night distance maps")
	check(view.hit == view._maps[&"night"], "night masks")
	view.set_variant(&"day")
	check(view._art.resource_path.ends_with("day/background.png"), "and back to day")
	view.get_parent().queue_free()


func test_the_attic_is_drawn_from_eight_layers_in_both_lights() -> void:
	for v in [&"day", &"night"]:
		var set := ATTIC.layers_for(v)
		check(set != null, "%s has a layer set" % v)
		var order: Array[StringName] = []
		for l in set.layers:
			order.append(l.id)
			check(ResourceLoader.exists(l.path), "%s %s layer is in the project" % [v, l.id])
		check_eq(order.slice(0, 2), [&"background", &"contact_shadows"] as Array[StringName], "%s: room, then contact shadows" % v)
		check(order.find(&"foreground_clutter") > order.find(&"storage"), "%s: foreground clutter over every object" % v)
		check(order.find(&"foreground_rocks") > order.find(&"foreground_clutter"), "%s: rocks last" % v)
		check(set.index_of_hotspot(&"quenching") > set.index_of_hotspot(&"casting"), "%s: the barrel stands in front of the bench" % v)
		check(set.index_of_hotspot(&"forging") > set.index_of_hotspot(&"quenching"), "%s: the anvil in front of the barrel" % v)
		check_eq(set.index_of_hotspot(&"lantern"), -1, "%s: the lantern is art and light, not a hotspot" % v)
	var night := ATTIC.layers_for(&"night")
	var emission := night.layers.filter(func(l: InteriorLayer) -> bool: return l.additive)
	check_eq(emission.size(), 1, "night adds the lantern's glow as one additive layer")
	var view := _view()
	check(view.is_layered(), "the attic view draws layers, not one flat painting")
	_move(view, INSIDE[&"casting"])
	_run(view, 0.3)
	check(view.occluding_from() == ATTIC.layers_for(&"day").index_of_hotspot(&"casting") + 1, "the bench's glow is covered by the barrel and everything after it")
	view.get_parent().queue_free()


func test_scale_follows_the_view() -> void:
	for view_size in [Vector2(1920, 1080), Vector2(1280, 720)]:
		var view := _view(view_size)
		var p: Vector2 = INSIDE[&"exit"]
		check(view.to_source(view.to_local_point(p)).distance_to(p) < 0.01, "%s: cursor and art share one transform" % view_size)
		check_near(view.art_scale(), view_size.x / 1670.0, 0.001, "%s: the glow widths scale with the art" % view_size)
		_move(view, INSIDE[&"casting"])
		check_eq(view.target, &"casting", "%s: hover lands on the same object" % view_size)
		view.get_parent().queue_free()


# --- The attic in the running world ---------------------------------------------------------------

func test_attic_routes_in_the_world() -> void:
	CraftingFeature.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	CraftSettings.persist = false
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await get_tree().process_frame
	await get_tree().process_frame
	var feature: CraftingFeature = world.features.get_node(^"Crafting")
	world.rascal.global_position = feature.door.global_position + Vector2(0, Grid.TILE_SIZE)
	await get_tree().process_frame
	var e := InputEventAction.new()
	e.action = &"interact"
	e.pressed = true
	feature._unhandled_input(e)
	check(feature.in_attic(), "E at the workshop door goes into the attic")
	check(not feature.is_open(), "not straight into the crafting screen")
	check(not world.rascal.input_enabled, "Rascal does not walk around under the attic")
	check(world.context.hud.interior_mode(), "the hotbar, minimap and hints fold away over the painted room")
	var view := feature.attic.view
	# The forge opens the crafting screen as the Blacksmithing menu.
	view.activated.emit(&"smelting")
	check(feature.is_open(), "the forge opens the crafting screen")
	check(view.input_locked, "the attic waits under it")
	feature.close_screen()
	check(not feature.is_open() and feature.in_attic(), "closing it returns to the attic")
	check(not view.input_locked and not world.rascal.input_enabled, "the attic takes input again; Rascal stays put")
	# The chest opens home storage, over the attic.
	view.activated.emit(&"storage")
	check(feature.attic.storage_window.visible, "the chest opens home storage")
	feature._process(0.016)
	check(view.input_locked, "the room waits while storage is open")
	feature.attic.storage_window.close()
	feature._process(0.016)
	check(not view.input_locked, "and wakes when it closes")
	# The pack window (Tab) still opens over the room and holds it too.
	world.context.hud.inventory_window.visible = true
	feature._process(0.016)
	check(view.input_locked, "the room waits while the pack is open")
	world.context.hud.inventory_window.visible = false
	feature._process(0.016)
	check(not view.input_locked, "and wakes when it closes")
	# Esc with nothing in flight leaves.
	view.back_requested.emit()
	check(not feature.in_attic(), "Esc leaves")
	check(world.rascal.input_enabled, "and Rascal can move again")
	check(not world.context.hud.interior_mode(), "with the full HUD back")
	world.queue_free()
	await get_tree().process_frame
	CraftingFeature.reset_persistent()
