extends TestCase
## Inventory polish: weight and encumbrance, drag-and-drop transfers, equipping and stowing
## tools (right-click and drag), the pack window's mouse wiring, the XP tracks and widgets, the
## display font, and the theme fixes (frame wash inside the border, tabs keep their size).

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


# --- Weight ---------------------------------------------------------------------------------

func test_pack_weight_counts_the_pack_not_the_shimmer() -> void:
	var pack := Inventory.starting_pack()
	var ore := Defs.item(&"iron_ore")
	pack.add(ore, 10)
	check_near(pack.weight(), 10.0 * ore.weight, 0.001, "pack weight is unit weight times quantity")
	pack.move_stack_to(pack.shimmer, 0)
	check_near(pack.weight(), 0.0, 0.001, "moving the stack into the Shimmer makes it weightless")
	check_near(pack.shimmer.weight(), 0.0, 0.001, "the Shimmer itself weighs nothing")


func test_unit_weights_follow_the_inventory_design() -> void:
	check_near(Defs.item(&"iron_ore").weight, 1.0, 0.001, "iron ore 1 lb")
	check_near(Defs.item(&"coal").weight, 0.4, 0.001, "coal 0.4 lb")
	check_near(Defs.item(&"trufula_root").weight, 0.5, 0.001, "Trufula root 0.5 lb")
	check_near(Defs.item(&"tungsten_ore").weight, 2.5, 0.001, "Tungsten ore 2.5 lb")
	check_near(Defs.item(&"wooden_support").weight, 1.0, 0.001, "support 1 lb")


func test_capacity_comes_from_attributes() -> void:
	var hero := HeroSheet.new()
	hero.str_attr = 10
	hero.end_attr = 8
	hero.dex_attr = 4
	hero.int_attr = 6
	var cfg: InventoryConfig = load(Inventory.CONFIG_PATH)
	check_near(CarryLoad.capacity_for(hero, cfg), 20.0 * 18 + 10.0 * 10, 0.001, "20 lb per STR and END, 10 per DEX and INT")


func test_carried_weight_includes_tools_and_tiers_follow_shares() -> void:
	var pack := Inventory.starting_pack()
	var belt := ToolBelt.starting_kit()
	var load := CarryLoad.new(pack, belt)
	load.capacity = 100.0
	# R4 lantern: the lantern is no longer in the off hand (it is a pack item); an off-hand torch
	# still counts.
	belt.off_hand = Defs.item(&"torch")
	var tools_w := belt.tools[0].def.weight + belt.tools[1].def.weight + belt.off_hand.weight
	check_near(load.carried(), tools_w, 0.001, "carried tools and the off-hand torch count toward the load")
	check_eq(load.tier(70.0), CarryLoad.Tier.COMFORTABLE, "70% comfortable")
	check_eq(load.tier(90.0), CarryLoad.Tier.BURDENED, "90% burdened")
	check_eq(load.tier(110.0), CarryLoad.Tier.OVERLOADED, "110% overloaded")
	check_eq(load.tier(140.0), CarryLoad.Tier.STRAINING, "140% straining")
	check_eq(load.tier(160.0), CarryLoad.Tier.IMMOBILE, "160% too heavy")
	check(load.sprint_allowed(CarryLoad.Tier.BURDENED), "burdened can still sprint")
	check(not load.sprint_allowed(CarryLoad.Tier.OVERLOADED), "overloaded can't sprint")
	check(load.sprint_cost_multiplier(CarryLoad.Tier.BURDENED) > 1.0, "burdened sprinting costs more")
	check(load.speed_multiplier(CarryLoad.Tier.OVERLOADED) < 1.0, "overloaded is slower")
	check(load.speed_multiplier(CarryLoad.Tier.STRAINING) < load.speed_multiplier(CarryLoad.Tier.OVERLOADED), "straining is slower still")


func test_collect_stops_at_the_weight_limit_but_add_does_not() -> void:
	var pack := Inventory.starting_pack()
	var ore := Defs.item(&"iron_ore")
	pack.collect_weight_limit = 5.0 * ore.weight
	check_eq(pack.collect(ore, 8), 3, "collection stops at the weight limit")
	check_eq(pack.count(ore), 5, "five units collected")
	check(pack.too_heavy_to_collect(ore), "weight, not slots, is what stops it")
	check_eq(pack.add(ore, 3), 0, "a deliberate add (crafting, purchase) ignores the weight limit")


func test_encumbrance_slows_rascal_and_blocks_sprint_in_the_world() -> void:
	_make_world()
	await physics_frames(2)
	var ctx := world.context
	var feature := world.features.get_node(^"Inventory") as InventoryFeature
	check(feature != null, "the inventory feature is loaded")
	check_eq(ctx.rascal.speed_multiplier, 1.0, "no penalty with the starting kit")
	ctx.carry_load.capacity = ctx.carry_load.carried() / 1.1
	await physics_frames(2)
	check_eq(feature.tier, CarryLoad.Tier.OVERLOADED, "carrying 110% of capacity is overloaded")
	check(ctx.rascal.speed_multiplier < 1.0, "overloaded Rascal walks slower")
	check(ctx.rascal.sprint_blocked_by_load, "and can't sprint")
	check_near(ctx.inventory.collect_weight_limit, ctx.carry_load.capacity * 1.5 - ctx.carry_load.tools_weight(), 0.01, "collection limit follows the capacity")
	ctx.carry_load.refresh_capacity()
	await physics_frames(2)
	check_eq(ctx.rascal.speed_multiplier, 1.0, "back to normal at full capacity")
	check(not ctx.rascal.sprint_blocked_by_load, "sprint allowed again")
	await _cleanup()


# --- Drag-and-drop transfers ------------------------------------------------------------------

func test_transfer_to_empty_same_and_different_slots() -> void:
	var pack := Inventory.starting_pack()
	var ore := Defs.item(&"iron_ore")
	var coal := Defs.item(&"coal")
	pack.add(ore, 30)
	pack.add(coal, 5)
	check(pack.transfer_to_slot(0, pack, 5), "move onto an empty slot")
	check(pack.slots[0] == null and pack.slots[5].item == ore, "the ore now sits in slot 5")
	check(pack.transfer_to_slot(5, pack, 1), "drop the ore onto the coal: they swap")
	check(pack.slots[1].item == ore and pack.slots[5].item == coal, "swapped")
	# Into the Shimmer: only 20 materials fit per slot; the rest stays behind.
	check(pack.transfer_to_slot(1, pack.shimmer, 2), "drag ore into a Shimmer slot")
	check_eq(pack.shimmer.slots[2].qty, 20, "the Shimmer slot takes its stack limit")
	check_eq(pack.slots[1].qty, 10, "the rest stays in the pack")
	check_near(pack.weight(), 10 * ore.weight + 5 * coal.weight, 0.001, "and only that rest still weighs")
	check(pack.transfer_to_slot(1, pack.shimmer, 2) == false, "a full Shimmer stack can't take more")
	check(pack.shimmer.transfer_to_slot(2, pack, 1), "drag it back onto the pack's ore")
	check_eq(pack.slots[1].qty, 30, "tops up the same item")


func test_swap_refused_when_a_stack_would_not_fit() -> void:
	var pack := Inventory.starting_pack()
	var ore := Defs.item(&"iron_ore")
	var coal := Defs.item(&"coal")
	pack.add(ore, 30)
	pack.shimmer.add(coal, 5)
	check(not pack.can_transfer_to_slot(0, pack.shimmer, 0), "30 ore can't swap into a 20-limit Shimmer slot")
	check(not pack.transfer_to_slot(0, pack.shimmer, 0), "so the swap is refused")
	check(pack.slots[0].qty == 30 and pack.shimmer.slots[0].item == coal, "nothing moved")


func test_transfer_weight_delta_previews_the_shimmer() -> void:
	var pack := Inventory.starting_pack()
	var ore := Defs.item(&"iron_ore")
	pack.add(ore, 30)
	check_near(pack.transfer_weight_delta(0, pack.shimmer, 0), -20.0 * ore.weight, 0.001, "only the 20 that fit stop weighing")
	check_near(pack.transfer_weight_delta(0, pack, 4), 0.0, 0.001, "moving inside the pack changes nothing")


# --- Equipping and stowing ------------------------------------------------------------------

func test_stow_and_equip_keep_the_tool_instance() -> void:
	var pack := Inventory.starting_pack()
	var belt := ToolBelt.starting_kit()
	var pick := belt.tools[0]
	pick.durability = 77
	check_eq(InventoryFeature.stow_belt_tool(belt, 0, pack), "", "stowing works")
	check(belt.find(&"basic_pickaxe") == null, "the pickaxe left the belt")
	check_eq(pack.stowed_tools(), [pick] as Array[ToolInstance], "the same tool sits in the pack")
	check(pack.slots[0].has("tool"), "the slot keeps the tool instance")
	check(InventoryFeature.is_equippable(pack, 0), "a stowed tool can be equipped")
	check_eq(InventoryFeature.equip_from_slot(pack, 0, belt), "", "equipping works")
	check(belt.selected() == pick, "the pickaxe is back in hand")
	check_eq(pick.durability, 77, "durability survived the round trip")
	check(pack.slots[0] == null, "the slot is empty again")


func test_stowed_tools_never_stack_and_move_whole() -> void:
	var pack := Inventory.starting_pack()
	var belt := ToolBelt.starting_kit()
	var pick := belt.tools[0]
	InventoryFeature.stow_belt_tool(belt, 0, pack)
	check_eq(pack.add(pick.def, 1), 0, "another pickaxe item fits")
	check(pack.slots[1] != null and not pack.slots[1].has("tool"), "but in its own slot")
	check_eq(pack.move_stack_to(pack.shimmer, 0), 1, "the stowed tool moves to the Shimmer")
	check(pack.shimmer.slots[0].tool == pick, "with its instance")


func test_crafted_pickaxe_is_equippable() -> void:
	var pack := Inventory.starting_pack()
	var belt := ToolBelt.starting_kit()
	CraftItems.add(pack, &"boughsteel_pickaxe", 1, CraftGrade.A)
	check(InventoryFeature.is_equippable(pack, 0), "a crafted pickaxe can be taken in hand")
	check_eq(InventoryFeature.grade_letter(pack.slots[0]), &"A", "its grade shows on the slot")
	check_eq(InventoryFeature.equip_from_slot(pack, 0, belt), "", "equip it")
	check_eq(belt.selected().def.tool_type, ToolDef.ToolType.PICKAXE, "a pickaxe is in hand")
	check_eq(CraftTools.grade_of_tool(belt.selected()), CraftGrade.A, "the A grade came along")
	check_eq(belt.tools.size(), 3, "added to the belt, the basic pickaxe kept")


func test_materials_are_not_equippable() -> void:
	var pack := Inventory.starting_pack()
	pack.add(Defs.item(&"coal"), 3)
	check(not InventoryFeature.is_equippable(pack, 0), "coal can't be held")
	check(InventoryFeature.equip_from_slot(pack, 0, ToolBelt.starting_kit()) != "", "equipping it is refused")


func test_belt_remove_and_insert_keep_the_selection() -> void:
	var belt := ToolBelt.starting_kit()
	belt.add(ToolInstance.new(Defs.item(&"sword")))
	belt.select(2)
	var sword := belt.selected()
	belt.remove_at(0)
	check(belt.selected() == sword, "removing an earlier tool keeps the sword selected")
	belt.insert(ToolInstance.new(Defs.item(&"basic_pickaxe")), 0, false)
	check(belt.selected() == sword, "inserting before it keeps it selected too")
	belt.remove_at(belt.index_of(sword))
	check(belt.selected() != null, "removing the held tool selects another")


# --- The pack window ------------------------------------------------------------------------

func test_window_right_click_equips_and_stows() -> void:
	_make_world()
	await physics_frames(2)
	var ctx := world.context
	var window := world.hud.inventory_window
	window.visible = true
	await physics_frames(2)
	check_eq(window.belt_buttons.size(), ctx.tools.tools.size(), "one belt slot per carried tool")
	check_eq(window.hand_buttons.size(), 2, "main and off hand")
	check((window.hand_buttons[0] as UiItemSlot).item == ctx.tools.selected().def, "main hand shows the held tool")
	var count := ctx.tools.tools.size()
	(window.belt_buttons[1] as UiItemSlot).secondary_pressed.emit()
	await physics_frames(1)
	check_eq(ctx.tools.tools.size(), count - 1, "right-click on a belt tool stows it")
	check_eq(ctx.inventory.stowed_tools().size(), 1, "it is in the pack")
	var slot := -1
	for i in ctx.inventory.capacity:
		if ctx.inventory.slots[i] != null and ctx.inventory.slots[i].has("tool"):
			slot = i
	check(slot >= 0, "found the stowed tool's slot")
	(window.pack_buttons[slot] as UiItemSlot).secondary_pressed.emit()
	await physics_frames(1)
	check_eq(ctx.tools.tools.size(), count, "right-click in the pack equips it again")
	check(ctx.inventory.stowed_tools().is_empty(), "and the pack no longer holds it")
	await _cleanup()


func test_window_drag_and_drop_moves_stacks() -> void:
	_make_world()
	await physics_frames(2)
	var ctx := world.context
	var ore := Defs.item(&"iron_ore")
	ctx.inventory.add(ore, 12)
	var window := world.hud.inventory_window
	window.visible = true
	await physics_frames(2)
	var src := -1
	for i in ctx.inventory.capacity:
		if ctx.inventory.slots[i] != null and ctx.inventory.slots[i].item == ore:
			src = i
	var from := window.pack_buttons[src] as UiItemSlot
	var data: Variant = from.drag_provider.call()
	check(data is ItemDragData, "dragging a pack slot carries ItemDragData")
	check_eq((data as ItemDragData).qty, 12, "with the stack's quantity")
	var target := window.shimmer_buttons[1] as UiItemSlot
	check(target._can_drop_data(Vector2.ZERO, data), "the empty Shimmer slot accepts it")
	check_eq(target.drop_state, 1, "and shows the valid highlight")
	target._drop_data(Vector2.ZERO, data)
	await physics_frames(1)
	check_eq(ctx.inventory.shimmer.slots[1].qty, 12, "the stack moved into that Shimmer slot")
	check_eq(ctx.inventory.count_here(ore), 0, "and left the pack")
	# A tool dragged from the belt onto the pack stows it.
	var belt_data: Variant = (window.belt_buttons[0] as UiItemSlot).drag_provider.call()
	var empty := window.pack_buttons[ctx.inventory.slots.find(null)] as UiItemSlot
	check(empty._can_drop_data(Vector2.ZERO, belt_data), "a pack slot accepts a belt tool")
	var n := ctx.tools.tools.size()
	empty._drop_data(Vector2.ZERO, belt_data)
	await physics_frames(1)
	check_eq(ctx.tools.tools.size(), n - 1, "dropping it there stowed it")
	# Material onto a hand: refused, with the danger highlight.
	ctx.inventory.add(Defs.item(&"coal"), 2)
	await physics_frames(1)
	var coal_i := -1
	for i in ctx.inventory.capacity:
		if ctx.inventory.slots[i] != null and ctx.inventory.slots[i].item == Defs.item(&"coal"):
			coal_i = i
	var coal_data := ItemDragData.from_slot(&"pack", ctx.inventory, coal_i)
	var hand := window.hand_buttons[0] as UiItemSlot
	check(not hand._can_drop_data(Vector2.ZERO, coal_data), "coal can't go in a hand")
	check_eq(hand.drop_state, -1, "the hand shows the danger highlight")
	await _cleanup()


func test_window_load_bar_previews_a_hovered_click() -> void:
	_make_world()
	await physics_frames(2)
	var ctx := world.context
	var ore := Defs.item(&"iron_ore")
	ctx.inventory.add(ore, 30)
	var window := world.hud.inventory_window
	window.visible = true
	await physics_frames(2)
	for b in window.pack_buttons:
		if (b as UiItemSlot).item == ore:
			window._hovered = b
	window._update_hover_preview()
	var fits := 30 - HudInventoryWindow._left_after_add(ctx.inventory.shimmer, { "item": ore, "qty": 30 })
	check(fits > 0 and fits <= 30, "some of the ore fits in the Shimmer")
	check_near(window.weight_bar.preview(), -fits * ore.weight, 0.001, "hovering previews what a click would move to the Shimmer")
	check(window.weight_bar.numbers_text().contains("→"), "the numbers show where the load would land")
	await _cleanup()


func test_character_page_shows_stats_and_xp() -> void:
	_make_world()
	await physics_frames(2)
	MiningFeature.persistent_xp = 130
	var window := world.hud.inventory_window
	window.visible = true
	window.show_page(2)
	await physics_frames(2)
	check_eq(window.current_page(), 2, "professions page open")
	check_eq(window.xp_bars.size(), XpTracks.all().size(), "one XP bar per track")
	var mining: UiXpBar = null
	for b in window.xp_bars:
		if b.track.get("id") == &"mining":
			mining = b
	check(mining != null, "mining has a bar")
	check_eq(mining.level_text(), "Level 2", "130 mining XP is level 2 (100 for the first level)")
	check(mining.numbers_text().begins_with("30 / 150"), "30 into a 150 XP level: " + mining.numbers_text())
	await _cleanup()


# --- XP ---------------------------------------------------------------------------------------

func test_xp_tracks_share_one_shape() -> void:
	HeroSheet.reset_persistent()
	MiningFeature.reset_persistent_xp()
	var tracks := XpTracks.all()
	var ids := tracks.map(func(t: Dictionary) -> StringName: return t.id)
	check(ids.has(&"combat") and ids.has(&"mining") and ids.has(&"blacksmithing"), "combat, mining and blacksmithing tracks")
	for t in tracks:
		for key in ["id", "label", "kind", "level", "into", "needed", "total", "icon", "item"]:
			check(t.has(key), "%s has %s" % [t.id, key])
	HeroSheet.get_persistent().progression.xp = 25
	var c := XpTracks.track(&"combat")
	check_eq(c.level, 2, "25 combat XP is level 2")
	check_eq(c.into, 5, "5 XP into level 2 (level 2 starts at 20)")
	HeroSheet.reset_persistent()


func test_xp_feed_pops_up_on_gain() -> void:
	_make_world()
	await physics_frames(2)
	var feed := world.hud.xp_feed
	check(feed.visible_tracks().is_empty(), "nothing shown at rest")
	MiningFeature.persistent_xp += 6
	await get_tree().create_timer(HudXpFeed.POLL_SECONDS + 0.1).timeout
	check(feed.visible_tracks().has(&"mining"), "a mining gain shows the mining bar")
	await _cleanup()


# --- Theme and font -------------------------------------------------------------------------

func test_display_font_is_swappable_and_used() -> void:
	check(ResourceLoader.exists(UiTokens.FONT_DISPLAY), "the display font file exists")
	var f := UiTheme.display_font()
	check(f is FontVariation and (f as FontVariation).base_font != null, "display_font() wraps it")
	var t := UiTheme.build()
	check(t.has_font("font", "DisplayTitle"), "DisplayTitle uses the display face")
	check(t.has_font("font", "DisplayLabel"), "DisplayLabel too")


func test_display_font_is_lanternwood_with_tabular_digits() -> void:
	check(UiTokens.FONT_DISPLAY.ends_with("Lanternwood-Regular.ttf"), "Lanternwood is the display face")
	var base: Font = load(UiTokens.FONT_DISPLAY)
	var text := "The Lantern Below the Mill STR 12 END 9 DEX 14 INT 7 SKL 11 0123456789 !?.,:;'\"()[]{}-+%&"
	var missing := ""
	for i in text.length():
		if not base.has_char(text.unicode_at(i)):
			missing += text[i]
	check(missing == "", "every character of the acceptance strings is in Lanternwood (missing: '%s')" % missing)
	check(base.has_char(UiTokens.SILVER_GLYPH.unicode_at(0)), "the silver mark is in the face")
	var w1 := base.get_string_size("11111", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var w8 := base.get_string_size("88888", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	check(is_equal_approx(w1, w8), "digits share one advance (11111 %.1f vs 88888 %.1f)" % [w1, w8])
	var fv := UiTheme.display_font() as FontVariation
	check(fv.fallbacks.size() > 0, "characters Lanternwood lacks fall back to the heading face")


func test_frame_wash_sits_inside_the_border() -> void:
	var sb := UiTheme.build().get_stylebox("panel", "MainFrame") as StyleBoxTexture
	if sb == null:
		check(true, "no frame art: placeholder box")
		return
	check(sb.expand_margin_top < 0.0 and sb.expand_margin_bottom < 0.0, "the wash is pulled in at the top and bottom")
	check(sb.expand_margin_left < 0.0 and sb.expand_margin_right < 0.0, "and at the sides")
	var hud := UiTheme.build().get_stylebox("panel", "HudFrame") as StyleBoxTexture
	check(hud != null and hud.expand_margin_top < 0.0, "HUD windows get the same inset")


func test_tab_states_keep_the_painted_body_on_the_rect() -> void:
	var t := UiTheme.build()
	var normal := t.get_stylebox("normal", "TabButton") as StyleBoxTexture
	var selected := t.get_stylebox("pressed", "TabButton") as StyleBoxTexture
	if normal == null or selected == null:
		check(true, "no tab art")
		return
	var pad_n := UiTheme.body_pad("ui_tab_normal")
	var pad_s := UiTheme.body_pad("ui_tab_selected")
	check(not pad_n.is_empty() and not pad_s.is_empty(), "both tab states measured")
	check_eq(normal.expand_margin_left, float(pad_n[0]), "normal state pads by its own body")
	check_eq(selected.expand_margin_left, float(pad_s[0]), "selected state pads by its own body")
	# The painted body (texture minus padding) maps onto the same control rect in both states.
	check(pad_n != pad_s, "the two states really do paint different bounds (so per-state pads matter)")
