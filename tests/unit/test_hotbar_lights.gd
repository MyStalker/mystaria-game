extends TestCase
## Lights on the hotbar (R4, Stalker 2026-12-15: "It should be possible to activate a lantern as an
## item in your hotbar, you don't need an off hand slot for it. You do need an off hand slot for a
## torch."): the lantern's button opens and closes its shutter with the off hand empty or full,
## the lantern never takes the off hand, a torch only gives light held in the off hand (its button
## takes it there), toggling is free in combat while a torch can't change hands there, and the
## layout and the lights' state survive saving and changing maps.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
## A long dark hall: Rascal at S, nothing else lit once the cave dressing's lights are put out.
const ROWS := [
	"######################",
	"#....................#",
	"#.S..................#",
	"#....................#",
	"######################",
]

var world: World


func _map() -> TerrainMap:
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	return map


func _make_world(inv: Inventory = null, tools: ToolBelt = null) -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(_map(), &"underground", inv, tools)
	return world


func _teardown() -> void:
	if world != null:
		world.free()
		world = null
	await get_tree().process_frame


func _lighting() -> Node:
	return get_tree().get_first_node_in_group(&"lighting")


## Puts out every light but the ones Rascal carries.
func _only_rascals_lights() -> void:
	for n in get_tree().get_nodes_in_group(&"light_source"):
		if n is CarriedLantern:
			continue
		if n is EnemyLantern:
			n.doused = true
		elif n.has_method("set_on"):
			n.set_on(false)
		elif "on" in n:
			n.on = false
	_lighting().update_now()


func _drag_of(item: ItemDef, inv: Inventory) -> ItemDragData:
	for k in inv.capacity:
		if inv.slots[k] != null and inv.slots[k].item == item:
			return ItemDragData.from_slot(&"pack", inv, k)
	return null


## A cell three tiles right of the spawn: inside the torch's and the lantern's reach.
const NEAR := Vector2i(5, 2)


func test_lantern_toggles_from_a_hotbar_slot_with_an_empty_off_hand() -> void:
	_make_world()
	await physics_frames(2)
	_only_rascals_lights()
	var bar := world.hud.hotbar
	var belt := world.context.tools
	var inv := world.context.inventory
	var lantern := Defs.item(&"oil_lantern") as LightItemDef
	check(belt.off_hand == null, "the off hand starts empty")
	check_eq(inv.count(lantern), 1, "the lantern is carried in the pack")
	check(belt.lit_lantern(inv) == lantern, "and it starts lit (as the cave lighting set it)")
	var slot := HotbarLayout.DEFAULT_LANTERN_SLOT
	check_eq(bar.slot_text(slot), "Oil Lantern", "its button is on the Tools tab (key 4)")
	bar.refresh()
	check(bar.slots[slot].lit, "the lit lantern's slot glows")
	check(_lighting().is_cell_lit(NEAR), "lit round Rascal")
	check_eq(bar.press_key(KEY_4), "shuttered", "its key closes the shutter")
	await physics_frames(2)
	check(belt.lit_lantern(inv) == null, "shutter closed")
	check(belt.off_hand == null, "the off hand is still empty")
	bar.refresh()
	check(not bar.slots[slot].lit, "the slot stops glowing")
	check(not _lighting().is_cell_lit(NEAR), "dark round Rascal")
	check_eq(bar.activate(slot), "lit", "clicking it opens the shutter again")
	await physics_frames(2)
	check(_lighting().is_cell_lit(NEAR), "lit again")
	# Taken off the bar and dragged back from the pack onto another slot.
	bar.dropped_outside(slot)
	check(bar.layout.find(&"tools", &"item", &"oil_lantern") < 0, "button removed")
	var d := _drag_of(lantern, inv)
	check(bar.can_drop(9, d), "a lantern can go on the hotbar")
	bar.drop(9, d)
	check_eq(bar.slot_text(9), "Oil Lantern", "dropped on slot 10")
	check_eq(bar.press_key(KEY_0), "shuttered", "its new key works")
	check_eq(world.hud.hotbar.press_key(KEY_0), "lit", "and again")
	# Whatever is in the hands, the lantern keeps working: pickaxe, prospector, nothing.
	for i in belt.tools.size():
		belt.select(i)
		check_eq(bar.activate(9), "shuttered", "toggles with tool %d in hand" % i)
		check_eq(bar.activate(9), "lit", "and back")
	# The L key does the same.
	check(not _lighting().toggle_lantern(), "L closes the shutter")
	check(_lighting().toggle_lantern(), "L opens it")
	await _teardown()


func test_lantern_does_not_take_the_off_hand_slot() -> void:
	_make_world()
	await physics_frames(2)
	var belt := world.context.tools
	var inv := world.context.inventory
	var lantern := Defs.item(&"oil_lantern")
	var torch := Defs.item(&"torch")
	var win := world.hud.inventory_window
	var off_slot := win.hand_buttons[1] as UiItemSlot
	check(not off_slot.drop_checker.call(_drag_of(lantern, inv)), "the off hand refuses a lantern")
	check(off_slot.drop_checker.call(_drag_of(torch, inv)), "it takes a torch")
	check_eq(belt.take_torch(inv, torch), "held", "torch in the off hand")
	check(belt.toggle_lantern(inv) == false, "lantern shuttered with the torch held")
	check(belt.off_hand == torch, "the torch stays in the off hand")
	check(belt.toggle_lantern(inv), "lantern lit again with the torch held")
	check(belt.off_hand == torch and belt.lit_lantern(inv) == lantern, "both give light at once")
	check(world.rascal.find_child("CarriedLantern", false, false) != null, "the lantern hangs at the belt")
	check(world.rascal.find_child("CarriedTorch", false, false) != null, "the torch is in hand")
	var lighting := _lighting()
	check(lighting.lantern.light_is_on() and lighting.torch.light_is_on(), "two lights on Rascal")
	# The inventory window's right-click on the lantern toggles it too, the off hand untouched.
	win._on_slot_secondary(inv, _drag_of(lantern, inv).index)
	check(belt.lit_lantern(inv) == null and belt.off_hand == torch, "right-click shutters it, torch still held")
	# A lantern that leaves the pack goes out.
	belt.toggle_lantern(inv)
	inv.remove(lantern, 1)
	check(belt.lit_lantern(inv) == null, "no lantern carried: no lantern light")
	check(not lighting.lantern.light_is_on(), "its light is out")
	await _teardown()


func test_torch_only_lights_when_in_the_off_hand() -> void:
	_make_world()
	await physics_frames(2)
	_only_rascals_lights()
	var bar := world.hud.hotbar
	var belt := world.context.tools
	var inv := world.context.inventory
	var torch := Defs.item(&"torch") as LightItemDef
	check(torch.needs_hand, "a torch needs a hand")
	check_near(torch.light_radius_tiles, CaveLight.RADIUS_TILES[&"wall_torch"], 0.001, "as bright as a wall torch")
	belt.toggle_lantern(inv)
	await physics_frames(2)
	check(belt.lit_lantern(inv) == null, "lantern shuttered for the test")
	check_eq(inv.count(torch), 1, "a torch in the pack")
	check(not _lighting().torch.light_is_on(), "a torch in the pack gives no light")
	check(not _lighting().is_cell_lit(NEAR), "dark")
	bar.drop(7, _drag_of(torch, inv))
	check_eq(bar.slot_text(7), "Torch", "torch button on slot 8")
	bar.refresh()
	check(not bar.slots[7].lit, "not lit while in the pack")
	check_eq(bar.press_key(KEY_8), "held", "its key takes it in the off hand")
	await physics_frames(2)
	check(belt.off_hand == torch, "held in the off hand")
	check_eq(inv.count(torch), 0, "out of the pack")
	check(_lighting().torch.light_is_on(), "burning")
	check(_lighting().is_cell_lit(NEAR), "lights the hall")
	bar.refresh()
	check(bar.slots[7].lit, "slot glows while held")
	check_eq(bar.slots[7].count, 1, "still counts the torch in hand")
	check(bar.off_hand.item == torch, "the dock's off-hand slot shows it")
	check(belt.carried_lantern(inv) != null and belt.lit_lantern(inv) == null, "the lantern stays shuttered in the pack")
	check_eq(bar.activate(7), "stowed", "pressing it again puts it away")
	await physics_frames(2)
	check(belt.off_hand == null and inv.count(torch) == 1, "back in the pack")
	check(not _lighting().is_cell_lit(NEAR), "dark again")
	await _teardown()


func test_lights_in_combat() -> void:
	_make_world()
	await physics_frames(2)
	var feature := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var bar := world.hud.hotbar
	var belt := world.context.tools
	var inv := world.context.inventory
	var lantern := Defs.item(&"oil_lantern")
	check_eq(int(feature.item_requirement(lantern).actions), 0, "the lantern's button costs no action")
	bar.layout.place_item(&"combat", 12, &"oil_lantern")
	bar.layout.place_item(&"combat", 13, &"torch")
	feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(3, 2))
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)
	feature.dice_script = [1, 20, 1]  # opening miss; Rascal acts first
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(3, 2)
	feature.start_swing()
	await physics_frames(40)
	check(feature.in_combat, "combat started")
	for i in 600:
		if feature.is_player_turn() and not feature.is_busy():
			break
		await get_tree().physics_frame
	await get_tree().process_frame
	check_eq(bar.current_tab(), &"combat", "Combat tab open")
	var me := feature.encounter.player()
	me.actions_left = 2
	var was_lit := belt.lit_lantern(inv) != null
	var r := bar.activate(12)
	check_eq(r, "lit" if not was_lit else "shuttered", "the lantern toggles in combat")
	check_eq(me.actions_left, 2, "free: no action spent (GUESS)")
	# Once per turn (Stalker, December 16): a second press this turn changes nothing.
	var now_lit := belt.lit_lantern(inv) != null
	check_eq(bar.activate(12), "once per turn", "a second toggle this turn is refused")
	check_eq(belt.lit_lantern(inv) != null, now_lit, "the shutter stays as it was")
	bar.refresh()
	check(bar.slots[12].disabled, "the button greys out for the rest of the turn")
	check_eq(_lighting().toggle_lantern(), now_lit, "L is refused too")
	# A new turn of Rascal's allows one more.
	feature._on_turn_started(me)
	check_eq(bar.activate(12), "shuttered" if now_lit else "lit", "next turn it toggles again")
	check_eq(bar.activate(13), "locked", "a torch can't be taken in hand in combat")
	check(belt.off_hand == null, "off hand unchanged")
	await _teardown()


func test_layout_and_lights_persist() -> void:
	# The hotbar layout: the lantern's button survives saving; a save from before lanterns lived on
	# the hotbar gets it once; a removed one stays removed.
	var l := HotbarLayout.new()
	l.move(&"tools", HotbarLayout.DEFAULT_LANTERN_SLOT, 6)
	var copy := HotbarLayout.new()
	copy.from_dict(l.to_dict())
	copy.view_from_dict(l.view_to_dict())
	check_eq(copy.find(&"tools", &"item", &"oil_lantern"), 6, "the moved lantern button is saved")
	check(not copy.seed_lantern(), "already offered: nothing added")
	var old := HotbarLayout.new()
	old.remove(&"tools", HotbarLayout.DEFAULT_LANTERN_SLOT)
	var old_save := old.to_dict()
	var loaded := HotbarLayout.new()
	loaded.from_dict(old_save)  # an old save has no view (or no lantern_seeded in it)
	check(loaded.find(&"tools", &"item", &"oil_lantern") < 0, "an old save has no lantern button")
	check(loaded.seed_lantern(), "it is offered once")
	check_eq(loaded.find(&"tools", &"item", &"oil_lantern"), HotbarLayout.DEFAULT_LANTERN_SLOT, "in slot 4")
	loaded.remove(&"tools", HotbarLayout.DEFAULT_LANTERN_SLOT)
	var again := HotbarLayout.new()
	again.from_dict(loaded.to_dict())
	again.view_from_dict(loaded.view_to_dict())
	check(not again.seed_lantern(), "removed by the player: not offered again")
	check(again.find(&"tools", &"item", &"oil_lantern") < 0, "stays removed")
	# The lights' state carries to the next map with the pack and the belt.
	_make_world()
	await physics_frames(2)
	var inv := world.context.inventory
	var belt := world.context.tools
	belt.toggle_lantern(inv)
	belt.take_torch(inv, Defs.item(&"torch"))
	world.free()
	world = null
	await get_tree().process_frame
	_make_world(inv, belt)
	await physics_frames(2)
	check(world.context.tools.lit_lantern(inv) == null, "the shutter stays closed on the next map")
	check(world.context.tools.off_hand == Defs.item(&"torch"), "the torch is still in hand")
	check(not _lighting().lantern.light_is_on() and _lighting().torch.light_is_on(), "the lights match")
	check_eq(inv.count(Defs.item(&"oil_lantern")), 1, "no second lantern given")
	await _teardown()
