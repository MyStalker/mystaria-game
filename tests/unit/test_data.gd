extends TestCase
## Data definitions load and match the assignment's suggested balance.


func test_terrain_registry_loads_all_types() -> void:
	for id in [&"floor", &"soft_earth", &"stone", &"hard_rock", &"iron_ore_rock", &"rubble", &"bedrock"]:
		check(Defs.terrain(id) != null and Defs.terrain(id).id == id, "terrain %s registered" % id)
	check(Defs.terrain_count() >= 7, "at least 7 terrain types")


## The four mined materials (2026-12-11): coal, Trufula root, iron ore and Adamantite ore, with
## the item ids the blacksmithing design uses. Copper and ruby are gone.
func test_mined_materials_are_coal_trufula_iron_adamantite() -> void:
	var expected := {
		&"coal_ore_rock": &"coal", &"trufula_root_rock": &"trufula_root",
		&"iron_ore_rock": &"iron_ore", &"adamantite_ore_rock": &"adamantite_ore",
		&"coal_node": &"coal", &"trufula_root_node": &"trufula_root",
		&"iron_node": &"iron_ore", &"adamantite_node": &"adamantite_ore",
	}
	var minerals := {}
	for t in Defs.all_terrain():
		if t.mineral:
			minerals[t.id] = t.drop_item.id if t.drop_item != null else &""
	check_eq(minerals, expected, "mineral terrain and what each drops")
	for id in [&"copper_ore", &"ruby"]:
		check(not Defs.has_item(id), "%s is no longer an item" % id)
	# Each material has its own placeholder colour and its own prospector badge letter.
	var colors := {}
	var letters := {}
	for id in [&"coal", &"trufula_root", &"iron_ore", &"adamantite_ore"]:
		var item := Defs.item(id)
		colors[item.placeholder_color] = true
		letters[item.display_name.substr(0, 1)] = true
	check_eq(colors.size(), 4, "four different placeholder colours")
	check_eq(letters.size(), 4, "four different badge letters")
	# Trufula is a wood (worked cold), so its seam is drawn as roots, not as ore flecks.
	check(Defs.terrain(&"trufula_root_rock").texture != null, "Trufula root seam has its own root tile")
	# Trufula root is twice as hard to mine as iron and gives twice the XP (Stalker, 2026-12-11):
	# 12 strikes against 6 with the basic pickaxe, 20 XP against 10, underground and on the surface.
	var pick: ToolDef = Defs.item(&"basic_pickaxe")
	for pair in [[&"iron_ore_rock", &"trufula_root_rock"], [&"iron_node", &"trufula_root_node"]]:
		var iron := Defs.terrain(pair[0])
		var trufula := Defs.terrain(pair[1])
		check_eq(trufula.hardness, iron.hardness * 2.0, "%s is twice as hard as %s" % [pair[1], pair[0]])
		check_eq(iron.strikes_needed(pick.mining_power), 6, "%s strikes" % pair[0])
		check_eq(trufula.strikes_needed(pick.mining_power), 12, "%s strikes" % pair[1])
		check_eq(trufula.mining_xp, iron.mining_xp * 2, "%s gives twice the XP of %s" % [pair[1], pair[0]])
		check_eq(trufula.mining_xp, 20, "%s XP" % pair[1])


func test_basic_pickaxe_strike_counts_match_assignment() -> void:
	var pick: ToolDef = Defs.item(&"basic_pickaxe")
	check_eq(Defs.terrain(&"soft_earth").strikes_needed(pick.mining_power), 2, "soft earth strikes")
	check_eq(Defs.terrain(&"stone").strikes_needed(pick.mining_power), 4, "stone strikes")
	check_eq(Defs.terrain(&"iron_ore_rock").strikes_needed(pick.mining_power), 6, "ore rock strikes")
	check_eq(Defs.terrain(&"hard_rock").strikes_needed(pick.mining_power), 8, "hard rock strikes")
	check_eq(Defs.terrain(&"bedrock").strikes_needed(pick.mining_power), -1, "bedrock unbreakable")


func test_three_hardness_categories_and_ore_drop() -> void:
	var hard := {}
	for t in Defs.all_terrain():
		if t.excavatable and t.drop_item == null and t.id != &"rubble":
			hard[t.hardness] = true
	check(hard.size() >= 3, "three plain hardness categories")
	check_eq(Defs.terrain(&"iron_ore_rock").drop_item, Defs.item(&"iron_ore"), "ore rock drops iron ore")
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
	var ore: ItemDef = Defs.item(&"iron_ore")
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
