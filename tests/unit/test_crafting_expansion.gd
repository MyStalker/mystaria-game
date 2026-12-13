extends TestCase
## Smithing expansion, Phase 1 foundations (SMITHING_EXPANSION.md): tungsten replaces mined
## Adamantite ore, material handling, universal tool wear, unfinished workpieces, and the recipe
## chains the alloying, pressing, sintering and carving minigames plug into.


func _session(options: Dictionary = {}) -> CraftSession:
	if not options.has("rules"):
		options["rules"] = CraftRules.load_default(true)
	return CraftSession.standalone(options)


func _result(speed: float, precision: float, seconds: float = 10.0) -> CraftMinigameResult:
	var r := CraftMinigameResult.new()
	r.speed_score = speed
	r.precision_score = precision
	r.seconds = seconds
	return r


func _suspended(state: Dictionary, seconds: float, progress: float) -> CraftMinigameResult:
	var r := CraftMinigameResult.new()
	r.suspended = true
	r.state = state
	r.seconds = seconds
	r.progress = progress
	r.stage = "Roughed out"
	r.stamina_spent = 5.0
	return r


# --- Tungsten ------------------------------------------------------------------------------------

func test_tungsten_ore_replaces_mined_adamantite_ore() -> void:
	check(Defs.has_item(&"tungsten_ore"), "tungsten ore exists")
	check_eq(Defs.item(&"adamantite_ore").id, &"tungsten_ore", "the retired id resolves to tungsten ore (old data keeps working)")
	var cave: CaveGenConfig = load("res://data/config/cave_generation.tres")
	var ids := cave.vein_rules.map(func(r: OreVeinRule) -> StringName: return r.terrain_id)
	check(ids.has(&"tungsten_ore_rock") and not ids.has(&"adamantite_ore_rock"), "caves grow tungsten, not Adamantite: %s" % str(ids))
	check_eq(Defs.terrain(&"tungsten_ore_rock").drop_item.id, &"tungsten_ore", "tungsten rock drops tungsten ore")
	check_eq(Defs.terrain(&"tungsten_node").drop_item.id, &"tungsten_ore", "surface nodes too")
	var shop: ShopConfig = load("res://data/config/crafting/shop.tres")
	check(shop.entries.any(func(e: Variant) -> bool: return e.item_id == &"tungsten_ore"), "Mel buys tungsten ore")
	check(not shop.entries.any(func(e: Variant) -> bool: return e.item_id == &"adamantite_ore"), "and no longer Adamantite ore")
	# Finished Adamantite stays: it is the manufactured material.
	check(Defs.has_item(&"adamantite_billet") and Defs.has_item(&"adamantite_hammer"), "Adamantite billets and equipment remain")
	check(CraftRules.load_default().materials.find(&"adamantite") != null, "Adamantite is still a working material")


func test_boughsteel_needs_coal_and_adamantite_is_tungsten_and_iron() -> void:
	var catalog := CraftCatalog.load_default()
	var b := catalog.recipe(&"boughsteel_billets").step(&"alloy")
	check(b.inputs.has(&"coal") and b.inputs.has(&"iron_ore"), "Boughsteel alloying takes iron ore and coal (the carbon)")
	var a := catalog.recipe(&"adamantite_billets")
	var ops := a.steps.map(func(st: CraftStepDef) -> StringName: return st.operation)
	check_eq(ops, [&"press", &"sinter", &"alloy", &"smelt", &"cast"], "Adamantite: press, sinter, alloy, smelt, cast")
	check(a.step(&"press").inputs.has(&"tungsten_ore"), "from tungsten ore")
	check(a.step(&"alloy").inputs.has(&"iron_ore"), "alloyed with iron")
	check_eq(catalog.validate(), [] as Array[String], "every recipe references things that exist")


func test_trufula_is_never_fired() -> void:
	var catalog := CraftCatalog.load_default()
	var trufula := CraftRules.load_default().materials.find(&"trufula")
	for recipe in catalog.recipe_list():
		if recipe.material != &"trufula":
			continue
		for st in recipe.steps:
			check(trufula.allows(st.operation), "%s/%s is allowed on Trufula" % [recipe.id, st.id])
			check(not [&"smelt", &"cast", &"forge", &"quench", &"sinter"].has(st.operation), "no fire in %s" % recipe.id)
	check(not trufula.allows(&"forge"), "Trufula cannot be forged")


# --- Material handling ---------------------------------------------------------------------------

func test_adamantite_handles_at_half_speed_and_double_mass() -> void:
	var rules := CraftRules.load_default()
	var h := CraftHandling.for_material(rules.materials.find(&"adamantite"))
	check_near(h.speed, 0.5, 0.0001, "half manipulation speed")
	check_near(h.mass, 2.0, 0.0001, "twice the mass")
	check(h.impact_pitch < 1.0, "deeper impacts")
	check_near(h.scale_speed(100.0), 50.0, 0.0001, "speed limits halve")
	check_near(h.accel(10.0), 5.0, 0.0001, "the same push accelerates it half as fast")
	var b := CraftHandling.for_material(rules.materials.find(&"boughsteel"))
	check(b.is_reference(), "Boughsteel is the reference")
	# Independently configurable.
	var copy := CraftRules.load_default(true)
	copy.materials.find(&"adamantite").manipulation_speed = 0.8
	check_near(CraftHandling.for_material(copy.materials.find(&"adamantite")).mass, 2.0, 0.0001, "mass does not follow speed")


# --- Tool wear -----------------------------------------------------------------------------------

func test_demo_kit_has_four_of_each_carving_tool() -> void:
	var s := _session()
	for id in [&"boughsteel_carving_saw", &"boughsteel_carving_chisel", &"boughsteel_file"]:
		check_eq(CraftItems.count(s.workshop.rack, id), 4, "four %s" % id)
		check_eq(s.workshop.wear.list(id, CraftGrade.C).size(), 4, "each copy has its own durability")


func test_boughsteel_on_trufula_is_half_speed_and_four_times_wear() -> void:
	var s := _session()
	var recipe := s.catalog.recipe(&"trufula_haft")
	var ctx := s.build_context(recipe, recipe.step(&"carve"))
	check_near(ctx.tool_speed(&"carving_saw"), 0.5, 0.0001, "Boughsteel saws Trufula at half speed")
	check_near(ctx.tool_wear_factor(&"carving_saw"), 4.0, 0.0001, "and wears four times as fast")
	CraftItems.add(s.workshop.rack, &"adamantite_file", 1, CraftGrade.C)
	ctx = s.build_context(recipe, recipe.step(&"carve"))
	check_eq(ctx.implement(&"file").item_id, &"adamantite_file", "the Adamantite file is preferred on Trufula")
	check_near(ctx.tool_speed(&"file"), 1.0, 0.0001, "full speed")
	check_near(ctx.tool_wear_factor(&"file"), 1.0, 0.0001, "baseline wear")


func test_a_broken_tool_is_unusable_and_a_spare_can_be_taken() -> void:
	var s := _session()
	var recipe := s.catalog.recipe(&"trufula_haft")
	var ctx := s.build_context(recipe, recipe.step(&"carve"))
	var first := ctx.implement(&"carving_saw").copy_index
	var max_d: float = ctx.tool_condition(&"carving_saw").max
	check(max_d > 0.0, "carving saws wear out")
	# Wear units are charged before the 4x Trufula factor.
	var r := ctx.charge_wear(&"carving_saw", max_d / 4.0 + 0.01)
	check(r.just_broke and r.broken, "a quarter of the durability in removed material breaks a Boughsteel saw on Trufula")
	check(ctx.tool_broken(&"carving_saw"), "the copy in hand is broken")
	var copies := ctx.tool_copies(&"carving_saw")
	check_eq(copies.size(), 4, "the tray lists all four copies")
	check_eq(copies.filter(func(c: Dictionary) -> bool: return c.broken).size(), 1, "one of them broken")
	check(not ctx.swap_tool(&"carving_saw", &"boughsteel_carving_saw", CraftGrade.C, first), "a broken copy cannot be taken in hand")
	check(ctx.swap_to_spare(&"carving_saw"), "a spare can")
	check(not ctx.tool_broken(&"carving_saw"), "and works")
	check(ctx.implement(&"carving_saw").copy_index != first, "it is another copy")
	var best := s.workshop.best_tool(&"carving_saw", s.inventory)
	check(best.index != first, "the workshop never hands out the broken copy")
	check_eq(CraftItems.count(s.workshop.rack, &"boughsteel_carving_saw"), 4, "the broken saw stays in the workshop")


func test_when_every_copy_breaks_the_step_cannot_start() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"trufula_root", 2)
	for i in 4:
		s.workshop.wear.charge(&"boughsteel_file", CraftGrade.C, i, 99999.0)
	var run := s.start_run(&"trufula_haft")
	check(not run.manual_option().ok, "no working file, no carving")
	check_eq(run.manual_option().reason, "Needs a file.", "and it says what is missing")
	s.workshop.wear.repair_all()
	check(run.manual_option().ok, "repaired, it can start")


# --- Unfinished workpieces -----------------------------------------------------------------------

func test_suspended_work_keeps_its_inputs_and_progress() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"trufula_root", 4)
	var run := s.start_run(&"trufula_haft")
	var ctx := run.begin_manual()
	check(ctx != null and ctx.workpiece == null, "a fresh start")
	check_eq(CraftItems.count(s.inventory, &"trufula_root"), 2, "two roots were taken")
	check(run.finish_manual(_suspended({"removed": [1, 2, 3]}, 40.0, 0.4)) == null, "suspending gives no review")
	check_eq(run.outcome, &"suspended", "the run ends at a safe point")
	check_eq(s.workshop.workpieces.size(), 1, "the half-carved haft is kept")
	var w := s.workshop.workpieces[0]
	check_eq(w.component, &"trufula_haft", "with its intended component")
	check_eq(w.material, &"trufula", "material")
	check_eq(w.state, {"removed": [1, 2, 3]}, "and the minigame's shape")
	check_near(w.progress, 0.4, 0.0001, "and progress")
	check_eq(w.inputs.size(), 1, "and the roots it consumed")

	# A second component can be started while the first waits.
	var run2 := s.start_run(&"trufula_haft")
	run2.begin_manual()
	run2.finish_manual(_suspended({"removed": [9]}, 5.0, 0.1))
	check_eq(s.workshop.workpieces.size(), 2, "two unfinished hafts at once")
	check_eq(CraftItems.count(s.inventory, &"trufula_root"), 0, "each took its own roots")

	# Resume the first: nothing is consumed again and the state comes back.
	var again := s.resume_run(w)
	check_eq(again.current().step.id, &"carve", "the run picks up at carving")
	var ctx2 := again.begin_manual()
	check(ctx2 != null, "it can be resumed without more roots: %s" % again.last_error)
	check(ctx2.workpiece == w, "the minigame is handed the workpiece")
	var review := again.finish_manual(_result(1.0, 1.0, 50.0))
	check(review != null and review.passed(), "it finishes")
	check_eq(CraftItems.count(s.inventory, &"trufula_haft"), 1, "one haft made")
	check_eq(s.workshop.workpieces.size(), 1, "the other haft is still waiting, untouched")
	check_eq(s.workshop.workpieces[0].state, {"removed": [9]}, "with its own progress")
	check_near(review.stamina, 5.0, 0.0001, "stamina from the earlier sitting is counted once")


func test_prepared_charge_skips_alloying_without_a_penalty() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_alloy_charge", 1, CraftGrade.S)
	CraftItems.add(s.inventory, &"coal", 1)
	var run := s.start_run(&"boughsteel_billets")
	check_eq(run.entries[0].status, CraftChainEntry.Status.HELD, "alloying is already done")
	check_eq(run.current().step.id, &"smelt", "the run starts at smelting")
	check_eq(run.best_possible(run.index).grade, CraftGrade.S, "an S charge limits nothing")


func test_alloy_grade_carries_into_the_billets() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"iron_ore", 6)
	CraftItems.add(s.inventory, &"coal", 3)
	var run := s.start_run(&"boughsteel_billets")
	check_eq(run.current().step.id, &"alloy", "from raw ore the run starts with alloying")
	run.begin_manual()
	var alloy := run.finish_manual(_result(0.6, 0.6))
	check_eq(alloy.grade, CraftGrade.B, "a B alloy")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_alloy_charge", CraftGrade.B), 1, "leaves a B charge")
	run.begin_manual()
	var smelt := run.finish_manual(_result(1.0, 1.0))
	check_eq(smelt.grade, CraftGrade.B, "perfect smelting cannot beat the B alloy")
	run.begin_manual()
	run.finish_manual(_result(1.0, 1.0))
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet", CraftGrade.B), 2, "B billets: alloying precision reaches the product")
