extends TestCase
## S05: the combined equipment and pack window and its shared pieces: the symbol filter bar
## (combinable), the item grid, the rich item tooltip (sources, uses, comparison, burden, water
## payload) and the compatible-slot highlight.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
const ROWS := ["#######", "#..S..#", "#######"]

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(3, 1)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	HeroSheet.reset_persistent()
	MiningFeature.reset_persistent_xp()
	await get_tree().process_frame


# --- Filter bar -------------------------------------------------------------------------------

func test_filter_symbols_combine() -> void:
	var bar := UiFilterBar.new()
	add_child(bar)
	var ore := Defs.item(&"iron_ore")
	var pick := Defs.item(&"basic_pickaxe")
	var bread := Defs.item(&"trail_bread")
	check(bar.is_clear() and bar.matches(ore) and bar.matches(pick), "nothing on: everything shows")
	bar.set_active(&"material", true)
	check(bar.matches(ore) and not bar.matches(pick), "materials only")
	bar.set_active(&"tool", true)
	check(bar.matches(ore) and bar.matches(pick) and not bar.matches(bread), "materials and tools combine")
	bar.clear()
	bar.set_active(&"graded", true)
	check(bar.matches(pick, &"A") and not bar.matches(pick), "the graded symbol matches by grade letter")
	bar.clear()
	bar.search_box.text = "ore"
	check(bar.matches(ore) and not bar.matches(pick), "search narrows by name")
	for id: StringName in bar.buttons:
		check(not (bar.buttons[id] as Button).tooltip_text.is_empty(), "%s symbol has a label for accessible inspection" % id)
	bar.queue_free()


func test_filter_bar_reports_changes() -> void:
	var bar := UiFilterBar.new()
	add_child(bar)
	var hits := [0]
	bar.changed.connect(func() -> void: hits[0] += 1)
	(bar.buttons[&"tool"] as Button).button_pressed = true
	bar.clear()
	check(hits[0] >= 2, "toggling and clearing both emit changed")
	bar.queue_free()


# --- Grid -------------------------------------------------------------------------------------

func test_grid_shows_stacks_and_dims_filtered_ones() -> void:
	var grid := UiItemGrid.new(4, 2)
	add_child(grid)
	var stacks := [{ "item": Defs.item(&"iron_ore"), "qty": 5 }, null, { "item": Defs.item(&"basic_pickaxe"), "qty": 1 }]
	var configured := [0]
	grid.show_stacks(stacks, UiItemSlot.Kind.PACK, func(_s: UiItemSlot, _i: int, _st: Variant) -> void: configured[0] += 1)
	check_eq(grid.slots.size(), 3, "one slot per stack, empty ones included")
	check_eq(configured[0], 3, "the owner wires every slot")
	var bar := UiFilterBar.new()
	add_child(bar)
	bar.set_active(&"tool", true)
	grid.apply_filter(bar)
	check((grid.slots[0] as UiItemSlot).filtered, "the ore is dimmed by the tool filter")
	check(not (grid.slots[1] as UiItemSlot).filtered, "empty slots are never dimmed")
	check(not (grid.slots[2] as UiItemSlot).filtered, "the pickaxe passes")
	check_eq(grid.count_matching(bar), 1, "one stack matches")
	grid.queue_free()
	bar.queue_free()


# --- Tooltip ----------------------------------------------------------------------------------

func test_inspection_lists_sources_uses_and_diagram() -> void:
	var ore := ItemInspection.spec({ "item": Defs.item(&"iron_ore"), "qty": 12 })
	check(ore.has("uses") and String(" ".join(ore.uses)).to_lower().contains("boughsteel"), "iron ore is used for Boughsteel: %s" % str(ore.get("uses")))
	check(ore.has("sources") and String(ore.sources[0]).begins_with("Mined from"), "and is mined: %s" % str(ore.get("sources")))
	check(ore.has("diagram"), "with a miniature recipe diagram")
	var weight_row: Array = ore.props.filter(func(p: Array) -> bool: return p[0] == "Weight")[0]
	check(String(weight_row[1]).contains("in all"), "unit and stack weight: %s" % weight_row[1])
	var text := UiItemTooltip.to_text(ore)
	check(text.begins_with("Iron ore") and text.contains("Used for:"), "plain text mirrors the tooltip")
	var shimmer := ItemInspection.spec({ "item": Defs.item(&"iron_ore"), "qty": 3 }, { "weightless": true })
	check(UiItemTooltip.to_text(shimmer).contains("none in the Shimmer"), "Shimmer stacks say they weigh nothing")
	var control := UiItemTooltip.build(ore)
	check(control != null and control.get_child_count() > 3, "the rich tooltip builds")
	control.free()


func test_inspection_compares_with_the_tool_in_hand() -> void:
	var graded := CraftItems.variant(&"boughsteel_pickaxe", CraftGrade.A)
	var held := ToolInstance.new(Defs.item(&"basic_pickaxe"))
	var s := ItemInspection.spec({ "item": graded, "qty": 1 }, { "held": held })
	check_eq(s.get("grade"), &"A", "the grade letter is on the tooltip")
	check(s.has("compare"), "a pickaxe is compared with the pickaxe in hand")
	var power: Array = s.compare.rows[0]
	check_eq(power[0], "Mining power", "mining power first")
	check_eq(int(power[3]), 1, "the A-grade Boughsteel pickaxe mines harder than the basic one")
	var same := ItemInspection.spec({ "item": held.def, "qty": 1, "tool": held }, { "held": held })
	check(not same.has("compare"), "the held tool is not compared with itself")
	var bread := ItemInspection.spec({ "item": Defs.item(&"trail_bread"), "qty": 1 }, { "held": held })
	check(not bread.has("compare"), "food is not compared with a pickaxe")


func test_inspection_shows_water_payload_and_burden() -> void:
	var item := Defs.item(&"rope")
	var w := ItemInspection.water_info(item, { "amount": 3.0, "capacity": 4.0 })
	check_near(w.fill, 0.75, 0.001, "fill level")
	check_near(w.total, item.weight + 3.0, 0.001, "total is dry weight plus water")
	var s := ItemInspection.spec({ "item": item, "qty": 1, "water": { "amount": 3.0, "capacity": 4.0 } })
	check(UiItemTooltip.to_text(s).contains("Water 75%"), "the tooltip shows fill, dry and total weight")
	var load := CarryLoad.new(Inventory.starting_pack(), ToolBelt.starting_kit())
	load.capacity = 100.0
	var b := ItemInspection.spec({ "item": Defs.item(&"iron_ore"), "qty": 10 }, { "load": load, "load_delta": -10.0, "delta_label": "in the Shimmer" })
	check(String(b.get("burden", "")).contains("→"), "the projected load: %s" % b.get("burden", ""))


# --- The window -------------------------------------------------------------------------------

func test_window_has_thirteen_equipment_positions() -> void:
	_make_world()
	await physics_frames(2)
	var window := world.hud.inventory_window
	window.visible = true
	await physics_frames(2)
	check_eq(window.equipment_buttons.size(), 13, "2 hands, 10 accessories, 1 armour ensemble")
	var undecided := 0
	for id: StringName in window.equipment_buttons:
		var slot := window.equipment_buttons[id] as UiItemSlot
		check(not slot.empty_label.is_empty(), "%s is labelled" % id)
		if slot.empty_label == "Not yet decided":
			undecided += 1
	check_eq(undecided, 2, "the two undecided accessories are labelled placeholders")
	check(window.equipment_buttons[&"main_hand"] == window.hand_buttons[0], "main hand is the first hand slot")
	var figure_bottom: float = (window.equipment_buttons[&"main_hand"] as Control).get_global_rect().end.y
	check(window.shimmer_buttons[0].get_global_rect().position.y >= figure_bottom, "the Shimmer sits below the character")
	await _cleanup()


func test_hovering_a_tool_lights_the_hand() -> void:
	_make_world()
	await physics_frames(2)
	var ctx := world.context
	CraftItems.add(ctx.inventory, &"boughsteel_pickaxe", 1, CraftGrade.B)
	ctx.inventory.add(Defs.item(&"coal"), 3)
	var window := world.hud.inventory_window
	window.visible = true
	await physics_frames(2)
	var pick: UiItemSlot = null
	var coal: UiItemSlot = null
	for b in window.pack_buttons:
		var s := b as UiItemSlot
		if s.grade == &"B":
			pick = s
		elif s.item == Defs.item(&"coal"):
			coal = s
	window._hovered = pick
	window._update_compatible_slots()
	check_eq(window.compatible_hands(), [0] as Array[int], "a one-handed pickaxe lights the main hand")
	window._hovered = coal
	window._update_compatible_slots()
	check(window.compatible_hands().is_empty(), "coal lights nothing")
	var spec: Dictionary = pick.inspect.call()
	check(spec.has("burden") and spec.has("compare"), "the pack tooltip has the load preview and the comparison")
	window.filter_bar.set_active(&"material", true)
	await physics_frames(1)
	check(pick.filtered and not coal.filtered, "the material symbol dims the pickaxe, not the coal")
	await _cleanup()
