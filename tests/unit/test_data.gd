extends TestCase
## Data definitions load and match the assignment's suggested balance.


func test_terrain_registry_loads_all_types() -> void:
	for id in [&"floor", &"soft_earth", &"stone", &"hard_rock", &"copper_ore_rock", &"rubble", &"bedrock"]:
		check(Defs.terrain(id) != null and Defs.terrain(id).id == id, "terrain %s registered" % id)
	check(Defs.terrain_count() >= 7, "at least 7 terrain types")


func test_basic_pickaxe_strike_counts_match_assignment() -> void:
	var pick: ToolDef = Defs.item(&"basic_pickaxe")
	check_eq(Defs.terrain(&"soft_earth").strikes_needed(pick.mining_power), 2, "soft earth strikes")
	check_eq(Defs.terrain(&"stone").strikes_needed(pick.mining_power), 4, "stone strikes")
	check_eq(Defs.terrain(&"copper_ore_rock").strikes_needed(pick.mining_power), 6, "ore rock strikes")
	check_eq(Defs.terrain(&"hard_rock").strikes_needed(pick.mining_power), 8, "hard rock strikes")
	check_eq(Defs.terrain(&"bedrock").strikes_needed(pick.mining_power), -1, "bedrock unbreakable")


func test_three_hardness_categories_and_ore_drop() -> void:
	var hard := {}
	for t in Defs.all_terrain():
		if t.excavatable and t.drop_item == null and t.id != &"rubble":
			hard[t.hardness] = true
	check(hard.size() >= 3, "three plain hardness categories")
	check_eq(Defs.terrain(&"copper_ore_rock").drop_item, Defs.item(&"copper_ore"), "ore rock drops copper ore")
	check_eq(Defs.terrain(&"rubble").drop_item, null, "rubble drops nothing")


func test_tool_instance_durability() -> void:
	var tool := ToolInstance.new(Defs.item(&"basic_pickaxe"))
	check_eq(tool.durability, tool.def.max_durability, "starts full")
	tool.wear(tool.def.max_durability + 5)
	check_eq(tool.durability, 0, "clamped at zero")
	check(not tool.is_usable(), "exhausted tool unusable")
	tool.repair_full()
	check(tool.is_usable(), "repaired tool usable")


func test_inventory_stacks_and_capacity() -> void:
	var inv := Inventory.new(2)
	var ore: ItemDef = Defs.item(&"copper_ore")
	check_eq(inv.add(ore, ore.max_stack + 10), 0, "fits across two slots")
	check_eq(inv.count(ore), ore.max_stack + 10, "count")
	check_eq(inv.add(ore, ore.max_stack), 10, "overflow returned")
	check(inv.remove(ore, 5), "remove ok")
	check(not inv.remove(ore, 9999), "cannot over-remove")


func test_tool_belt_selection() -> void:
	var belt := ToolBelt.starting_kit()
	check_eq(belt.selected().def.id, &"basic_pickaxe", "pickaxe selected first")
	check(belt.selected_of_type(ToolDef.ToolType.PROSPECTOR) == null, "prospector not selected")
	belt.select(1)
	check_eq(belt.selected_of_type(ToolDef.ToolType.PROSPECTOR).def.id, &"prospector", "prospector selected")
	belt.select(7)
	check_eq(belt.selected_index, 1, "out-of-range selection ignored")
