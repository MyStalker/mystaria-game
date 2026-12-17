extends TestCase
## Crafting core rules against BLACKSMITHING_DESIGN.md: grades, carry-forward, F and scrap,
## the chain and step bar, records, repetition, XP and levels, transmutation, working stamina.
## Steps are resolved with hand-made minigame results, so no minigame scene is involved.


func _session(options: Dictionary = {}) -> CraftSession:
	if not options.has("rules"):
		options["rules"] = CraftRules.load_default(true)
	return CraftSession.standalone(options)


## Materials for a pickaxe from a prepared (grade S) Boughsteel alloy charge, so the run starts
## at smelting as it did before alloying existed. Prepared stock skips alloying; see
## test_crafting_workpieces.gd for runs that alloy from raw ore.
func _give_pickaxe_materials(s: CraftSession, times: int = 1) -> void:
	CraftItems.add(s.inventory, &"boughsteel_alloy_charge", times, CraftGrade.S)
	CraftItems.add(s.inventory, &"coal", times)
	CraftItems.add(s.inventory, &"wooden_handle", times)


func _result(speed: float, precision: float, seconds: float = 10.0) -> CraftMinigameResult:
	var r := CraftMinigameResult.new()
	r.speed_score = speed
	r.precision_score = precision
	r.seconds = seconds
	return r


## Plays the current step by hand with the given scores. Returns the review.
func _play(run: CraftRun, speed: float, precision: float, seconds: float = 10.0) -> CraftStepReview:
	var ctx := run.begin_manual()
	if ctx == null:
		failures.append("begin_manual refused: " + run.last_error)
		return null
	return run.finish_manual(_result(speed, precision, seconds))


## Plays every remaining step: manual steps with the given scores, automatic ones automatically.
func _play_all(run: CraftRun, speed: float = 1.0, precision: float = 1.0) -> void:
	while not run.is_finished():
		if run.current().step.automatic:
			if run.run_automatic() == null:
				failures.append("run_automatic refused: " + run.last_error)
				return
		elif _play(run, speed, precision) == null:
			return


func _step_names(run: CraftRun) -> Array:
	return run.entries.map(func(e: CraftChainEntry) -> String: return e.step.display_name)


# --- Data ------------------------------------------------------------------------------------

func test_content_is_consistent() -> void:
	var catalog := CraftCatalog.load_default()
	check_eq(catalog.validate(), [] as Array[String], "recipes and stations reference only things that exist")
	check_eq(catalog.recipe_list().size(), 9, "billets, pickaxe, hammer, chisel, shovel, tongs, Adamantite billets and hammer, Trufula haft")
	check_eq(catalog.station_list().size(), 4, "furnace, casting bench, forge, workbench")
	check_eq(catalog.tier_total_xp(&"boughsteel_basics"), 630, "the slice tier is worth 630 XP (500, plus the pickaxe's own smelt and cast since it pours into its own mould, plus 20 for each of the two alloying steps)")


func test_score_and_grade_thresholds() -> void:
	var g := CraftRules.load_default(true).grades
	check_near(g.score(1.0, 1.0), 100.0, 0.001, "perfect is 100")
	check_near(g.score(0.5, 1.0), 75.0, 0.001, "half speed, full precision is 75")
	check_near(g.score(2.0, 1.0), 100.0, 0.001, "speed is capped at 1")
	check_eq(g.grade_for_score(90.0), CraftGrade.S, "S from 90")
	check_eq(g.grade_for_score(89.9), CraftGrade.A, "just under 90 is A")
	check_eq(g.grade_for_score(75.0), CraftGrade.A, "A from 75")
	check_eq(g.grade_for_score(55.0), CraftGrade.B, "B from 55")
	check_eq(g.grade_for_score(35.0), CraftGrade.C, "C from 35")
	check_eq(g.grade_for_score(34.9), CraftGrade.F, "below 35 is F")
	check_eq(g.colour(CraftGrade.S).to_html(false), "e8b923", "S is gold")
	check_eq(g.colour(CraftGrade.A).to_html(false), "3fa34d", "A is green")
	check_eq(g.colour(CraftGrade.B).to_html(false), "f2e24b", "B is yellow")
	check_eq(g.colour(CraftGrade.C).to_html(false), "d64541", "C is red")


func test_config_changes_behaviour_without_code() -> void:
	var rules := CraftRules.load_default(true)
	rules.grades.grade_s_from = 80.0
	check_eq(rules.grades.grade_for_score(85.0), CraftGrade.S, "lowering the S threshold takes effect")
	rules.grades.speed_weight = 0.0
	rules.grades.precision_weight = 1.0
	check_near(rules.grades.score(0.0, 0.8), 80.0, 0.001, "changing the weights takes effect")
	check_eq(CraftRules.load_default().grades.grade_s_from, 90.0, "the shared config is untouched by a copy")


# --- Graded items ----------------------------------------------------------------------------

func test_graded_stacks_tell_grades_apart() -> void:
	var inv := Inventory.new(12)
	CraftItems.add(inv, &"boughsteel_billet", 2, CraftGrade.B)
	CraftItems.add(inv, &"boughsteel_billet", 1, CraftGrade.B)
	CraftItems.add(inv, &"boughsteel_billet", 1, CraftGrade.S)
	CraftItems.add(inv, &"coal", 5)
	check_eq(inv.capacity - inv.free_slots(), 3, "B billets share a stack, the S billet has its own, coal a third")
	check_eq(CraftItems.count(inv, &"boughsteel_billet"), 4, "counting every grade")
	check_eq(CraftItems.count(inv, &"boughsteel_billet", CraftGrade.B), 3, "counting one grade")
	check_eq(CraftItems.count_at_least(inv, &"boughsteel_billet", CraftGrade.A), 1, "counting A or better")
	check_eq(CraftItems.grade_of(inv.slots[0].item), CraftGrade.B, "a slot knows its grade")
	check_eq(CraftItems.quality_of(inv.slots[0].item), 1, "everything in the slice is Quality 1")
	check_eq(CraftItems.base_of(inv.slots[0].item).id, &"boughsteel_billet", "a slot knows its item")
	check_eq(inv.slots[0].item.display_name, "Boughsteel billet (B)", "the grade letter is in the name")
	check_eq(CraftItems.grade_of(inv.slots[2].item), CraftGrade.NONE, "coal has no grade")
	var taken := CraftItems.take(inv, &"boughsteel_billet", 2)
	check(taken.ok, "taking two billets works")
	check_eq(taken.lowest_grade, CraftGrade.B, "best first: one S and one B, so the worst taken is B")
	check_eq(CraftItems.count(inv, &"boughsteel_billet", CraftGrade.S), 0, "the S billet was used first")
	check(not CraftItems.take(inv, &"boughsteel_billet", 5).ok, "taking more than held is refused")
	check_eq(CraftItems.count(inv, &"boughsteel_billet"), 2, "a refused take removes nothing")


# --- The chain and the step bar --------------------------------------------------------------

func test_pickaxe_chain_is_smelt_cast_forge_quench_assemble() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_pickaxe")
	check_eq(_step_names(run), ["Alloy", "Smelt", "Cast", "Forge", "Quench", "Assemble"], "the whole chain is on the bar")
	check_eq(run.current().step.id, &"smelt", "the run starts at smelting")
	check_eq(run.missing_materials(), [] as Array[String], "nothing is missing")
	check(run.manual_option().ok, "the first step can be played")


func test_missing_materials_are_listed() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"iron_ore", 2)
	var run := s.start_run(&"boughsteel_pickaxe")
	var missing := run.missing_materials()
	check(missing.has("4 more Iron ore"), "iron ore shortfall is listed: %s" % str(missing))
	check(missing.has("3 more Coal"), "coal shortfall is listed (2 alloyed in as carbon, 1 burned as fuel)")
	check(missing.has("1 more Wooden handle"), "the bought handle is listed")
	check(not run.manual_option().ok, "the step cannot start")
	check(run.begin_manual() == null, "begin_manual refuses")
	check_eq(CraftItems.count(s.inventory, &"iron_ore"), 2, "a refused start consumes nothing")


func test_held_billets_show_as_done_and_the_run_starts_after_them() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.A)
	CraftItems.add(s.inventory, &"wooden_handle", 1)
	var run := s.start_run(&"boughsteel_hammer")
	check_eq(_step_names(run), ["Alloy", "Smelt", "Cast", "Forge", "Quench", "Assemble"], "the bar still shows the whole chain")
	check_eq(run.entries[0].status, CraftChainEntry.Status.HELD, "alloy shows as already done")
	check_eq(run.entries[1].status, CraftChainEntry.Status.HELD, "smelt shows as already done")
	check_eq(run.entries[2].status, CraftChainEntry.Status.HELD, "cast shows as already done")
	check_eq(run.entries[2].grade, CraftGrade.A, "in the colour of the billets held")
	check_eq(run.current().step.id, &"forge", "the run starts at forging")
	var best := run.best_possible(run.index)
	check_eq(best.grade, CraftGrade.A, "the pip shows the best grade possible")
	check_eq(best.reason, "Grade A boughsteel billet.", "with the reason")
	check_eq(run.best_possible(5).grade, CraftGrade.A, "later steps are limited too")


func test_held_forged_head_starts_at_quench() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_pick_head", 1, CraftGrade.S)
	CraftItems.add(s.inventory, &"wooden_handle", 1)
	var run := s.start_run(&"boughsteel_pickaxe")
	check_eq(_step_names(run), ["Alloy", "Smelt", "Cast", "Forge", "Quench", "Assemble"], "the bar shows the pickaxe's own chain")
	for i in 4:
		check_eq(run.entries[i].status, CraftChainEntry.Status.HELD, "%s shows as done" % run.entries[i].step.display_name)
	check_eq(run.current().step.id, &"quench", "the run starts at quenching")


# --- A whole pickaxe -------------------------------------------------------------------------

func test_perfect_pickaxe_end_to_end_with_grade_c_kit() -> void:
	var s := _session({"kit_grade": CraftGrade.C, "station_tier": &"low"})
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_pickaxe")
	_play_all(run)
	check_eq(run.outcome, &"completed", "the run completes")
	check_eq(run.result_item, &"boughsteel_pickaxe", "it makes the pickaxe")
	check_eq(run.result_grade, CraftGrade.S, "perfect play is an S even with the grade C kit on Low stations")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pickaxe", CraftGrade.S), 1, "an S pickaxe is in the inventory")
	check_eq(CraftItems.count(s.inventory, &"iron_ore"), 0, "the ore was used")
	check_eq(CraftItems.count(s.inventory, &"coal"), 0, "the coal was used")
	check_eq(CraftItems.count(s.inventory, &"wooden_handle"), 0, "the handle was used")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pick_head_casting"), 0, "the casting went into the head")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pick_head_hardened"), 0, "no intermediates are left over")
	check_near(s.vitals.work_units_spent, 14.0, 0.001, "a pickaxe is 14 work units (4 + 2 + 6 + 1 + 1)")
	check_eq(s.progress.total_xp(&"blacksmithing"), 200, "smelt 50 + cast 40 + forge 70 + quench 40")
	check_eq(run.entries.map(func(e: CraftChainEntry) -> int: return e.grade), [4, 4, 4, 4, 4, 4], "every chip is S (the prepared alloy charge too)")
	check_eq(run.entries[0].status, CraftChainEntry.Status.HELD, "the prepared charge skipped alloying")


func test_item_grade_is_its_lowest_step_grade() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_pickaxe")
	_play(run, 1.0, 1.0)            # smelt S
	_play(run, 1.0, 1.0)            # cast S
	var forge := _play(run, 0.6, 0.6)   # forge 60 = B
	check_eq(forge.grade, CraftGrade.B, "forging at 60 is a B")
	var quench := _play(run, 1.0, 1.0)  # quench perfect, but the head is B
	check_eq(quench.earned_grade, CraftGrade.S, "the play itself earned an S")
	check_eq(quench.grade, CraftGrade.B, "but a step cannot beat its worst input")
	check(quench.limited_by_inputs, "the review says the inputs limited it")
	check_eq(quench.cap_reason, "Grade B boughsteel pick head (unhardened).", "and names the input")
	var assemble := _play(run, 1.0, 1.0)  # assembly is played too; the head still caps it
	check_eq(assemble.grade, CraftGrade.B, "a perfect assembly of a B head is a B")
	check_eq(run.result_grade, CraftGrade.B, "the pickaxe carries its lowest step grade")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pickaxe", CraftGrade.B), 1, "a B pickaxe is in the inventory")


func test_smelt_grade_carries_into_casting() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_billets")
	var smelt := _play(run, 0.8, 0.8)   # 80 = A
	check_eq(smelt.grade, CraftGrade.A, "smelting at 80 is an A")
	check(not smelt.safe_stop, "molten metal is not a safe stopping point")
	check(not run.can_stop(), "the run cannot be stopped between smelting and casting")
	check_eq(run.best_possible(run.index).grade, CraftGrade.A, "the casting pip shows A")
	check_eq(run.best_possible(run.index).reason, "The smelt before it is grade A.", "because of the smelt")
	var cast := _play(run, 1.0, 1.0)
	check_eq(cast.grade, CraftGrade.A, "perfect casting of an A melt gives A billets")
	check(cast.safe_stop, "billets are a safe stopping point")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet", CraftGrade.A), 2, "two A billets")
	check_eq(run.outcome, &"completed", "the billets recipe is complete")


# --- F and scrap -----------------------------------------------------------------------------

func test_f_stops_the_run_and_returns_half_the_metal_as_scrap() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_pickaxe")
	_play(run, 1.0, 1.0)
	_play(run, 1.0, 1.0)
	var forge := _play(run, 0.2, 0.2)   # 20 = F
	check_eq(forge.grade, CraftGrade.F, "a score of 20 is an F")
	check_eq(run.outcome, &"failed", "an F stops the craft")
	check(run.is_finished(), "the run is over")
	check_eq(run.entries[3].status, CraftChainEntry.Status.FAILED, "the forge chip is failed")
	check_eq(run.entries[4].status, CraftChainEntry.Status.PENDING, "later chips stay undone")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet"), 0, "the step's inputs are consumed")
	check_eq(forge.scrap, {"item_id": &"boughsteel_scrap", "qty": 3}, "half of 6 units of metal comes back as scrap")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_scrap"), 3, "the scrap is in the inventory")
	check_eq(CraftItems.count(s.inventory, &"wooden_handle"), 1, "the handle was not reached, so it is kept")
	check_eq(s.progress.records_for(&"boughsteel_pickaxe", &"forge").size(), 0, "an F leaves no record")
	check_eq(s.progress.best_manual_grade(&"boughsteel_pickaxe", &"forge"), CraftGrade.NONE, "and pays no XP")


func test_minigame_failure_is_an_f_whatever_the_scores() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_billets")
	run.begin_manual()
	var r := _result(1.0, 1.0)
	r.failed = true
	r.fail_reason = &"burned"
	r.fail_text = "The charge burned."
	var review := run.finish_manual(r)
	check_eq(review.grade, CraftGrade.F, "a failed minigame is an F")
	check_eq(review.fail_reason, &"burned", "the reason reaches the review")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_scrap"), 3, "scrap comes back")
	check_eq(CraftItems.count(s.inventory, &"coal"), 0, "fuel is lost")


func test_scrap_replaces_ore_in_a_smelting_charge() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_scrap", 2)
	CraftItems.add(s.inventory, &"iron_ore", 4)
	CraftItems.add(s.inventory, &"coal", 3)
	var run := s.start_run(&"boughsteel_billets")
	check_eq(run.missing_materials(), [] as Array[String], "2 scrap and 4 ore make a full charge")
	_play_all(run)
	check_eq(run.outcome, &"completed", "the charge smelts")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_scrap"), 0, "the scrap is used up first")
	check_eq(CraftItems.count(s.inventory, &"iron_ore"), 0, "and the rest is ore")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet", CraftGrade.S), 2, "scrap has no grade and limits nothing")


func test_abandoning_molten_metal_is_an_f() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_billets")
	_play(run, 1.0, 1.0)
	var review := run.abandon()
	check(review != null and review.grade == CraftGrade.F, "walking away from the melt is an F")
	check_eq(run.outcome, &"failed", "the run ends")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_scrap"), 3, "half the metal comes back")


func test_stopping_at_a_safe_point_keeps_what_was_made() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_pickaxe")
	_play(run, 1.0, 1.0)
	_play(run, 1.0, 1.0)
	check(run.can_stop(), "after casting the run can stop")
	run.stop()
	check_eq(run.outcome, &"stopped", "the run is stopped")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pick_head_casting", CraftGrade.S), 1, "the pick head casting is kept")
	var again := s.start_run(&"boughsteel_pickaxe")
	check_eq(again.current().step.id, &"forge", "a later run picks up from the casting")


# --- Tools and stations ----------------------------------------------------------------------

func test_a_step_needs_its_tools_and_station() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	CraftItems.take(s.workshop.rack, &"boughsteel_shovel", 1)
	var run := s.start_run(&"boughsteel_billets")
	check(not run.manual_option().ok, "smelting cannot start without a shovel")
	check_eq(run.manual_option().reason, "Needs a shovel.", "and says why")
	CraftItems.add(s.inventory, &"boughsteel_shovel", 1, CraftGrade.B)
	check(run.manual_option().ok, "a shovel carried in the inventory counts")
	s.workshop.stations.erase(&"furnace")
	check_eq(run.manual_option().reason, "Needs a furnace.", "the station is needed too")


func test_best_tool_is_used_and_kit_toggle_swaps_grades() -> void:
	var s := _session()
	check_eq(s.workshop.kit_grade(s.rules), CraftGrade.C, "the starting kit is grade C")
	check_eq(s.workshop.best_tool(&"hammer").grade, CraftGrade.C, "the rack holds a C hammer")
	CraftItems.add(s.inventory, &"boughsteel_hammer", 1, CraftGrade.A)
	check_eq(s.workshop.best_tool(&"hammer", s.inventory).grade, CraftGrade.A, "a better hammer in the pack wins")
	s.workshop.set_kit(s.rules, CraftGrade.S)
	check_eq(s.workshop.kit_grade(s.rules), CraftGrade.S, "the test toggle swaps the kit to grade S")
	check_eq(CraftItems.count(s.workshop.rack, &"boughsteel_hammer"), 1, "it replaces the kit tools, it does not pile them up")
	var ctx := s.build_context(s.catalog.recipe(&"boughsteel_pickaxe"), s.catalog.recipe(&"boughsteel_pickaxe").step(&"forge"))
	check_eq(ctx.implement(&"hammer").grade, CraftGrade.S, "the minigame is handed the S hammer")
	check_near(ctx.power(&"hammer"), 0.7, 0.001, "which works at the one standard quality (Dec 17)")
	check_near(ctx.power(&"anvil"), 0.7, 0.001, "the anvil is still the Low station's")
	s.workshop.set_tier(&"forge", &"high")
	ctx = s.build_context(s.catalog.recipe(&"boughsteel_pickaxe"), s.catalog.recipe(&"boughsteel_pickaxe").step(&"forge"))
	check_near(ctx.power(&"anvil"), 1.0, 0.001, "switching the forge to High improves its built-in anvil")
	s.workshop.station(&"forge").fit_part(&"anvil", &"boughsteel_hammer", CraftGrade.B)
	ctx = s.build_context(s.catalog.recipe(&"boughsteel_pickaxe"), s.catalog.recipe(&"boughsteel_pickaxe").step(&"forge"))
	check_near(ctx.power(&"anvil"), 0.7, 0.001, "a fitted part works at the standard tool quality, not the tier's")


func test_tool_grade_never_changes_the_grade_of_a_step() -> void:
	var grades := []
	for setup in [[CraftGrade.C, &"low"], [CraftGrade.S, &"high"]]:
		var s := _session({"kit_grade": setup[0], "station_tier": setup[1]})
		_give_pickaxe_materials(s)
		var run := s.start_run(&"boughsteel_pickaxe")
		_play_all(run, 0.95, 0.9)
		grades.append(run.result_grade)
	check_eq(grades[0], CraftGrade.S, "92.5 is an S with the grade C kit on Low stations")
	check_eq(grades[1], grades[0], "and the same with the S kit on High stations")


# --- Records and repetition ------------------------------------------------------------------

func test_passing_a_step_stores_a_record_with_its_costs() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	CraftItems.add(s.inventory, &"coal", 2)
	var run := s.start_run(&"boughsteel_billets")
	run.begin_manual()
	var r := _result(1.0, 0.7, 28.0)
	r.stamina_spent = 30.0
	r.mana_spent = 4.0
	r.consumables = {&"coal": 2}
	var review := run.finish_manual(r)
	check(review.new_record, "the review announces the record")
	var records := s.progress.records_for(&"boughsteel_billets", &"smelt")
	check_eq(records.size(), 1, "one record is stored")
	var record := records[0]
	check_eq(record.grade, CraftGrade.A, "with its grade (85)")
	check_eq(record.input_grade, CraftGrade.S, "the prepared alloy charge is the only graded input (coal has no grade)")
	check_near(record.mana, 4.0, 0.001, "mana paid")
	check_near(record.stamina, 30.0, 0.001, "stamina paid")
	check_near(record.work_units, 4.0, 0.001, "work units charged")
	check_eq(record.consumables, {&"coal": 2}, "extra coal used")
	check_near(record.seconds, 28.0, 0.001, "minigame time")
	check_eq(record.equipment[&"shovel"].grade, CraftGrade.C, "the shovel and its grade")
	check_eq(record.equipment[&"furnace"].label, "A forge", "the furnace and its forge tier")
	check(record.equipment.has(&"bellows"), "and the bellows")


func test_repeat_reproduces_grade_and_costs_and_pays_no_xp() -> void:
	var s := _session()
	_give_pickaxe_materials(s, 2)
	CraftItems.add(s.inventory, &"coal", 4)
	var run := s.start_run(&"boughsteel_billets")
	run.begin_manual()
	var r := _result(1.0, 0.7, 20.0)
	r.stamina_spent = 30.0
	r.mana_spent = 4.0
	r.consumables = {&"coal": 2}
	run.finish_manual(r)
	_play(run, 1.0, 1.0)
	var xp_before := s.progress.total_xp(&"blacksmithing")
	s.stamina.refill()
	s.vitals.set_mana(100.0)
	var coal_before := CraftItems.count(s.inventory, &"coal")
	var work_before := s.vitals.work_units_spent

	var again := s.start_run(&"boughsteel_billets")
	var options := again.repeat_options()
	check_eq(options.size(), 1, "the smelting record is offered")
	check(options[0].ok, "and can be used: %s" % options[0].reason)
	var review := again.repeat(options[0].record)
	check_eq(review.how, &"repeat", "the step was repeated")
	check_eq(review.grade, CraftGrade.A, "it reproduces the recorded grade")
	check_eq(CraftItems.count(s.inventory, &"coal"), coal_before - 1 - 2, "the fuel coal and the recorded extra coal are used")
	check_near(s.vitals.mana(), 96.0, 0.001, "the recorded mana is charged")
	check_near(s.vitals.work_units_spent - work_before, 4.0, 0.001, "the recorded work units are charged")
	check_near(s.stamina.current, 20.0, 0.001, "30 stamina, less the 20 that regenerated over the recorded 20 seconds")
	var cast := again.repeat(again.best_usable_record())
	check_eq(cast.grade, CraftGrade.A, "casting repeats at the grade the A melt allowed")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet", CraftGrade.A), 4, "two more A billets")
	check_eq(s.progress.total_xp(&"blacksmithing"), xp_before, "repeats pay no XP")
	check_eq(s.progress.records_for(&"boughsteel_billets", &"smelt").size(), 1, "and never change records")


func test_repeat_needs_equal_or_better_equipment() -> void:
	var s := _session({"kit_grade": CraftGrade.S, "station_tier": &"high"})
	_give_pickaxe_materials(s, 2)
	var run := s.start_run(&"boughsteel_billets")
	_play_all(run)
	s.workshop.set_kit(s.rules, CraftGrade.C)
	var again := s.start_run(&"boughsteel_billets")
	var option: Dictionary = again.repeat_options()[0]
	# One tool quality for now (Dec 17): a C shovel repeats an S shovel's record.
	check(option.ok, "a record set with an S shovel can be repeated with a C shovel (%s)" % option.get("reason", ""))
	s.workshop.set_kit(s.rules, CraftGrade.S)
	s.workshop.set_tier(&"furnace", &"low")
	option = again.repeat_options()[0]
	check(not option.ok and option.reason.contains("worse than the one this record was set with"), "a worse furnace still blocks it, with the reason (%s)" % option.reason)
	option = again.repeat_options()[0]
	check(not option.ok, "nor at a worse furnace")
	s.workshop.set_tier(&"furnace", &"high")
	check(again.repeat_options()[0].ok, "with equipment as good, it can")
	s.rules.records_xp.repeat_needs_equal_or_better_equipment = false
	s.workshop.set_kit(s.rules, CraftGrade.C)
	check(again.repeat_options()[0].ok, "the rule can be switched off in the config")


func test_repeat_needs_inputs_as_good_as_recorded() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.S)
	var run := s.start_run(&"boughsteel_tongs")
	_play(run, 1.0, 1.0)
	check_eq(s.progress.records_for(&"boughsteel_tongs", &"forge")[0].input_grade, CraftGrade.S, "the record remembers its S billets")
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.B)
	var again := s.start_run(&"boughsteel_tongs")
	var option: Dictionary = again.repeat_options()[0]
	check(not option.ok, "B billets cannot repeat a record set with S billets")
	check_eq(option.reason, "Missing: 2 more Boughsteel billet at grade S or better.", "with the reason")
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.S)
	check(again.repeat_options()[0].ok, "with S billets it can")
	again.repeat(again.best_usable_record())
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet", CraftGrade.B), 2, "the repeat used the S billets, not the B ones")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_tongs", CraftGrade.S), 2, "and made S tongs again")


func test_whole_item_repeats_in_one_go_while_materials_last() -> void:
	var s := _session()
	_give_pickaxe_materials(s, 3)
	var run := s.start_run(&"boughsteel_pickaxe")
	check(not run.can_repeat_all(), "nothing to repeat before the first craft")
	_play_all(run, 1.0, 0.9)
	for n in 2:
		s.stamina.refill()
		var again := s.start_run(&"boughsteel_pickaxe")
		check(again.can_repeat_all(), "every step has a usable record")
		var reviews := again.repeat_all()
		check_eq(reviews.size(), 5, "all five steps resolve at once")
		check_eq(again.outcome, &"completed", "the pickaxe is made")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pickaxe", CraftGrade.S), 3, "three S pickaxes in all")
	var out_of_ore := s.start_run(&"boughsteel_pickaxe")
	check(not out_of_ore.can_repeat_all(), "with no materials left it cannot repeat")
	check_eq(out_of_ore.repeat_all().size(), 0, "and does nothing")


func test_records_keep_best_grade_and_cheapest_per_grade() -> void:
	var s := _session()
	var cfg := s.rules.records_xp
	var make := func(grade: int, mana: float, seconds: float) -> CraftRecord:
		var r := CraftRecord.new()
		r.recipe_id = &"boughsteel_billets"
		r.step_id = &"smelt"
		r.grade = grade
		r.mana = mana
		r.seconds = seconds
		return r
	s.progress.add_record(cfg, make.call(CraftGrade.C, 0.0, 30.0))
	s.progress.add_record(cfg, make.call(CraftGrade.B, 5.0, 30.0))
	s.progress.add_record(cfg, make.call(CraftGrade.A, 5.0, 30.0))
	check(s.progress.add_record(cfg, make.call(CraftGrade.S, 9.0, 20.0)), "a new best grade is kept")
	var grades := s.progress.records_for(&"boughsteel_billets", &"smelt").map(func(r: CraftRecord) -> int: return r.grade)
	check_eq(grades, [CraftGrade.S, CraftGrade.A, CraftGrade.B], "three records are kept, best grade first; the C was dropped")
	check(not s.progress.add_record(cfg, make.call(CraftGrade.A, 8.0, 30.0)), "a dearer record at a grade already held is not kept")
	check(s.progress.add_record(cfg, make.call(CraftGrade.A, 0.0, 40.0)), "a cheaper one replaces it")
	var a_record: CraftRecord = s.progress.records_for(&"boughsteel_billets", &"smelt")[1]
	check_near(a_record.mana, 0.0, 0.001, "the calm A that costs no mana is the A that is kept")
	var b_record: CraftRecord = s.progress.records_for(&"boughsteel_billets", &"smelt")[2]
	s.progress.set_pinned(b_record, true)
	s.progress.add_record(cfg, make.call(CraftGrade.S, 0.0, 25.0))
	check(s.progress.records_for(&"boughsteel_billets", &"smelt").has(b_record), "a pinned record is never dropped")
	cfg.records_kept_per_step = 1
	s.progress.set_pinned(b_record, false)
	s.progress.add_record(cfg, make.call(CraftGrade.C, 0.0, 10.0))
	check_eq(s.progress.records_for(&"boughsteel_billets", &"smelt").size(), 1, "records_kept_per_step is honoured")
	check_eq(s.progress.records_for(&"boughsteel_billets", &"smelt")[0].grade, CraftGrade.S, "and the best grade is the one kept")


# --- XP and levels ---------------------------------------------------------------------------

func test_xp_is_paid_for_new_and_improved_grades_only() -> void:
	var s := _session()
	_give_pickaxe_materials(s, 5)
	var smelt := func(score: float) -> CraftStepReview:
		var run := s.start_run(&"boughsteel_billets")
		var review := _play(run, score, score)
		run.abandon()
		return review
	check_eq(smelt.call(0.4).xp_gained, 20, "first C pays 40% of 50")
	check_eq(smelt.call(0.4).xp_gained, 0, "another C pays nothing")
	check_eq(smelt.call(0.8).xp_gained, 20, "improving to A pays up to 80%, less what C paid")
	check_eq(smelt.call(0.6).xp_gained, 0, "a B after an A pays nothing")
	check_eq(smelt.call(1.0).xp_gained, 10, "improving to S pays the last 20%")
	check_eq(s.progress.total_xp(&"blacksmithing"), 50, "the step has paid its full 50 and can pay no more")
	check_eq(s.progress.best_manual_grade(&"boughsteel_billets", &"smelt"), CraftGrade.S, "the best manual grade is remembered")


func test_levels_need_near_perfect_work_to_open_the_next_tier() -> void:
	var s := _session()
	var info := s.progress.level_info(s.rules, s.catalog)
	check_eq(info.level, 1, "Rascal starts at level 1")
	check_near(info.xp_per_level, 28.35, 0.001, "630 x 0.9 / 20 = 28.35 XP per level")
	check_near(info.next_tier_at, 567.0, 0.001, "567 XP opens the next tier")
	# Straight A's on every slice recipe: 80% of 630 = 504 XP.
	var slice := s.catalog.recipe_list().filter(func(r: CraftRecipe) -> bool: return r.tier == &"boughsteel_basics")
	for recipe: CraftRecipe in slice:
		for step in recipe.steps:
			s.progress.award_manual(s.rules, s.catalog, recipe, step, CraftGrade.A)
	check_eq(s.progress.total_xp(&"blacksmithing"), 504, "straight A's earn 504 of 630")
	check_eq(s.progress.level(s.rules, s.catalog), 18, "504 / 28.35 = 17 levels gained: level 18, not enough for the next tier")
	for recipe: CraftRecipe in slice:
		for step in recipe.steps:
			s.progress.award_manual(s.rules, s.catalog, recipe, step, CraftGrade.S)
	check_eq(s.progress.total_xp(&"blacksmithing"), 630, "all S earns the full 630")
	check(s.progress.level(s.rules, s.catalog) >= 21, "which reaches level 21, the level that opens the next tier")
	s.rules.records_xp.tier_order = [&"boughsteel_basics", &"next_tier"] as Array[StringName]
	check(s.progress.tier_unlocked(s.rules, s.catalog, &"blacksmithing", &"next_tier"), "the next tier is open at level 21")
	check_eq(s.rules.records_xp.max_level, 300, "professions go to level 300")


func test_progress_survives_saving_and_loading() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	_play_all(s.start_run(&"boughsteel_pickaxe"), 1.0, 0.8)
	s.progress.silver = 37
	s.progress.learn_transmutation(&"forge")
	var loaded := CraftProgress.from_dict(s.progress.to_dict())
	check_eq(loaded.total_xp(&"blacksmithing"), s.progress.total_xp(&"blacksmithing"), "XP survives")
	check_near(loaded.silver, 37.0, 0.001, "silver survives")
	check(loaded.knows_transmutation(&"forge"), "learned transmutations survive")
	check_eq(loaded.best_manual_grade(&"boughsteel_pickaxe", &"forge"), s.progress.best_manual_grade(&"boughsteel_pickaxe", &"forge"), "best grades survive")
	var before := s.progress.records_for(&"boughsteel_pickaxe", &"forge")[0]
	var after := loaded.records_for(&"boughsteel_pickaxe", &"forge")[0]
	check_eq(after.grade, before.grade, "records survive with their grade")
	check_eq(after.equipment[&"hammer"].grade, before.equipment[&"hammer"].grade, "and their equipment")
	check_near(after.work_units, before.work_units, 0.001, "and their costs")


# --- Transmutation ---------------------------------------------------------------------------

func test_transmutation_is_hidden_until_learned() -> void:
	var s := _session()
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_pickaxe")
	check(not run.transmute_option().visible, "the button is hidden at the start")
	check(run.transmute() == null, "and transmuting is refused")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_alloy_charge"), 1, "nothing was consumed")
	s.progress.learn_transmutation(&"smelt")
	var option := run.transmute_option()
	check(option.visible and option.ok, "once learned it is offered")
	check_near(option.mana, 12.0, 0.001, "smelting is 4 work units x 3 mana")
	check_eq(s.rules.transmutation.button_label, "Just fucking transmute it", "the button carries the approved label")


func test_transmutation_bypasses_tools_and_stations_costs_mana_and_pays_no_xp() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.S)
	s.progress.learn_transmutation(&"forge")
	# No hammer, no chisel, no forge at all.
	CraftItems.take(s.workshop.rack, &"boughsteel_hammer", 1)
	CraftItems.take(s.workshop.rack, &"boughsteel_chisel", 1)
	s.workshop.stations.erase(&"forge")
	var run := s.start_run(&"boughsteel_tongs")
	check(not run.manual_option().ok, "the step cannot be played without tools and a forge")
	var review := run.transmute()
	check(review != null, "but it can be transmuted: %s" % run.last_error)
	check_eq(review.grade, CraftGrade.S, "perfect speed and accuracy give an S")
	check_near(s.vitals.mana(), 82.0, 0.001, "a forge step costs 6 x 3 = 18 real mana")
	check_near(s.vitals.work_units_spent, 0.0, 0.001, "and no work units")
	check_eq(s.progress.total_xp(&"blacksmithing"), 0, "it pays no blacksmithing XP")
	check_eq(s.progress.best_manual_grade(&"boughsteel_tongs", &"forge"), CraftGrade.NONE, "manual records are untouched")
	check_eq(s.progress.records_for(&"boughsteel_tongs", &"forge").size(), 0, "no manual record is stored")
	var record := s.progress.transmute_record(&"boughsteel_tongs", &"forge")
	check(record != null and record.transmuted, "it stores its own record")
	check_near(record.mana, 18.0, 0.001, "which keeps the mana cost")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_tongs", CraftGrade.S), 1, "the tongs are made")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet"), 0, "materials are still consumed")


func test_transmutation_cannot_beat_a_lower_grade_input() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.B)
	s.progress.learn_transmutation(&"forge")
	var review := s.start_run(&"boughsteel_tongs").transmute()
	check_eq(review.grade, CraftGrade.B, "B billets make B tongs even when transmuted")
	check(review.limited_by_inputs, "the review says the inputs limited it")


func test_transmuted_record_repeats_for_its_mana() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_billet", 4, CraftGrade.S)
	s.progress.learn_transmutation(&"forge")
	s.start_run(&"boughsteel_tongs").transmute()
	var again := s.start_run(&"boughsteel_tongs")
	var options := again.repeat_options()
	check_eq(options.size(), 1, "the transmuted record is offered for repetition")
	check(options[0].record.transmuted and options[0].ok, "and is usable")
	again.repeat(options[0].record)
	check_near(s.vitals.mana(), 64.0, 0.001, "the repeat charges the recorded 18 mana again")
	s.vitals.set_mana(5.0)
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.S)
	check(not s.start_run(&"boughsteel_tongs").transmute_option().ok, "without the mana it cannot be transmuted")


# --- Working stamina and work costs ----------------------------------------------------------

func test_working_stamina_pool_follows_the_config() -> void:
	var s := _session({"max_mana": 200.0})
	check_near(s.stamina.capacity(), 60.0, 0.001, "30% of 200 mana")
	s.rules.stamina.working_stamina_fraction = 0.5
	check_near(s.stamina.capacity(), 100.0, 0.001, "changing the fraction changes the pool")
	s.stamina.current = 0.0
	s.rules.stamina.working_stamina_regen_per_second = 2.0
	s.stamina.regen(5.0)
	check_near(s.stamina.current, 10.0, 0.001, "regeneration follows the config")
	s.rules.stamina.stamina_overdraft_to_mana = 2.0
	var paid := s.stamina.spend(15.0)
	check(paid.ok, "spending past the pool works")
	check_near(paid.from_mana, 10.0, 0.001, "5 points the pool lacked cost 2 mana each")
	check_near(s.vitals.mana(), 190.0, 0.001, "and came out of real mana")


func test_work_units_are_charged_through_survival() -> void:
	var stats := PlayerStats.new(load("res://data/config/survival.tres"))
	var s := _session({"vitals": CraftVitals.from_stats(stats)})
	_give_pickaxe_materials(s)
	var run := s.start_run(&"boughsteel_billets")
	_play(run, 1.0, 1.0)
	check_near(stats.food, 99.0, 0.001, "smelting is 4 work units: 1 food")
	check_near(stats.water, 98.0, 0.001, "and 2 water")
	stats.debug_set(&"food", 0.0)
	stats.debug_set(&"water", 0.0)
	stats.debug_set(&"mana", 0.0)
	check(not run.manual_option().ok, "with no food, water or mana the next step cannot start")
	check(run.begin_manual() == null, "begin_manual refuses")
	check(run.carry_active, "the melt is still waiting")
	stats.debug_restore(&"all")
	check(_play(run, 1.0, 1.0) != null, "once restored the step can be played")


# --- The pickaxe as a tool -------------------------------------------------------------------

func test_crafted_pickaxe_stats_follow_the_grade_table() -> void:
	var rules := CraftRules.load_default(true)
	var stone := Defs.terrain(&"stone")
	var expected := {CraftGrade.C: [1.0, 200, 4], CraftGrade.B: [1.35, 280, 3], CraftGrade.A: [1.7, 340, 3], CraftGrade.S: [2.0, 400, 2]}
	for grade: int in expected:
		var tool := CraftTools.make_tool_instance(rules, &"boughsteel_pickaxe", grade)
		check(tool != null and tool.def.tool_type == ToolDef.ToolType.PICKAXE, "a crafted pickaxe is a real pickaxe")
		check_near(tool.def.mining_power, expected[grade][0], 0.001, "mining power at grade %s" % CraftGrade.letter(grade))
		check_eq(tool.def.max_durability, expected[grade][1], "durability at grade %s" % CraftGrade.letter(grade))
		check_eq(tool.durability, expected[grade][1], "it starts at full durability")
		check_eq(stone.strikes_needed(tool.def.mining_power), expected[grade][2], "strikes to break stone at grade %s" % CraftGrade.letter(grade))
		check_eq(CraftTools.grade_of_tool(tool), grade, "the tool remembers its grade")
	check_eq(Defs.terrain(&"soft_earth").strikes_needed(rules.tools.pickaxe_power_s), 1, "an S pickaxe breaks soft earth in one hit")


func test_equipping_a_crafted_pickaxe_replaces_the_belt_pickaxe() -> void:
	var s := _session()
	var belt := ToolBelt.starting_kit()
	CraftItems.add(s.inventory, &"boughsteel_pickaxe", 1, CraftGrade.A)
	check(CraftTools.equip_pickaxe(s.rules, s.inventory, belt, CraftGrade.A), "equipping works")
	check_eq(belt.tools[0].def.id, &"boughsteel_pickaxe", "the belt now holds the crafted pickaxe")
	check_near(belt.tools[0].def.mining_power, 1.7, 0.001, "at its grade's mining power")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pickaxe"), 0, "it left the inventory")
	check_eq(belt.tools.size(), 2, "the prospector is still on the belt")
	check(not CraftTools.equip_pickaxe(s.rules, s.inventory, belt, CraftGrade.S), "a pickaxe Rascal does not hold cannot be equipped")


func test_lowest_suitable_grade_is_used_unless_best_is_chosen() -> void:
	var s := _session()
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.S)
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.B)
	var run := s.start_run(&"boughsteel_tongs")
	check(run.has_input_choice(), "S and B billets are both held: there is a choice")
	check_eq(run.best_possible(run.index).grade, CraftGrade.B, "by default the lowest grade that will do is used")
	run.use_best_inputs = true
	check_eq(run.best_possible(run.index).grade, CraftGrade.S, "choosing the best materials lifts the limit")
	_play(run, 1.0, 1.0)
	check_eq(CraftItems.count(s.inventory, &"boughsteel_tongs", CraftGrade.S), 1, "S tongs from the S billets")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet", CraftGrade.B), 2, "the B billets are untouched")
	var plain := s.start_run(&"boughsteel_tongs")
	check(not plain.has_input_choice(), "with only B billets left there is no choice")
	_play(plain, 1.0, 1.0)
	check_eq(CraftItems.count(s.inventory, &"boughsteel_billet"), 0, "the B billets were used")


func test_silver_keeps_two_decimals() -> void:
	var p := CraftProgress.new()
	check_near(p.silver, 0.0, 0.0001, "a new game starts with no silver (the shop grants the starting amount)")
	p.silver = 2.5
	p.silver += 0.004
	check_near(p.silver, 2.5, 0.0001, "silver is kept to two decimal places")
	p.silver = 12.345
	check_near(p.silver, 12.35, 0.0001, "and rounded to the nearest hundredth")


## "Crafting works with items both from your inventory and storage. In terms of taking tools and
## ingredients" (Stalker, December 16): the pack, its Shimmer and home storage (the rack) alike.
func test_crafting_takes_ingredients_from_pack_shimmer_and_storage() -> void:
	var pack := Inventory.starting_pack()
	var s := _session({"inventory": pack})
	for st in CraftItems.stacks(s.workshop.rack, &"iron_ore"):
		CraftItems.remove(s.workshop.rack, &"iron_ore", st.qty, st.grade)
	CraftItems.add(pack, &"iron_ore", 2)
	CraftItems.add(pack.shimmer, &"iron_ore", 2)
	CraftItems.add(s.workshop.rack, &"iron_ore", 2)
	check_eq(s.store.count(&"iron_ore"), 6, "counted across the pack, the Shimmer and storage")
	var plan := s.store.take(&"iron_ore", 5)
	check(plan.ok, "five can be taken from the three together")
	check_eq(s.store.count(&"iron_ore"), 1, "one left")
	check(not s.store.take(&"iron_ore", 2).ok, "all or nothing")
	check_eq(s.store.count(&"iron_ore"), 1, "nothing taken by the refused take")
	# Results still go to the pack first, then storage, never into the Shimmer.
	var used := pack.shimmer.used_slots()
	s.store.add(&"coal", 3)
	check_eq(pack.shimmer.used_slots(), used, "results do not land in the Shimmer")


func test_crafting_takes_tools_from_storage_pack_or_shimmer() -> void:
	var pack := Inventory.starting_pack()
	var s := _session({"inventory": pack})
	var design := &"file"
	for id in [&"boughsteel_file", &"adamantite_file"]:
		for st in CraftItems.stacks(s.workshop.rack, id):
			CraftItems.remove(s.workshop.rack, id, st.qty, st.grade)
	check(s.workshop.best_tool(design, pack).is_empty(), "no file anywhere")
	CraftItems.add(pack.shimmer, &"boughsteel_file", 1, CraftGrade.B)
	var best := s.workshop.best_tool(design, pack)
	check_eq(best.get("item_id", &""), &"boughsteel_file", "a file kept in the Shimmer is found")
	CraftItems.remove(pack.shimmer, &"boughsteel_file", 1, CraftGrade.B)
	CraftItems.add(pack, &"boughsteel_file", 1, CraftGrade.C)
	check_eq(s.workshop.best_tool(design, pack).get("grade", CraftGrade.NONE), CraftGrade.C, "one in the pack is found")
	CraftItems.add(s.workshop.rack, &"boughsteel_file", 1, CraftGrade.A)
	check_eq(s.workshop.best_tool(design, pack).get("grade", CraftGrade.NONE), CraftGrade.A, "and the better one in storage wins")
	check_eq(s.workshop.tool_places(pack).size(), 3, "storage, pack and Shimmer")


## A step's ingredients split between the pack and storage, with its tool only in storage.
func test_a_step_runs_with_ingredients_split_between_pack_and_storage() -> void:
	var s := _session()
	for id in [&"iron_ore", &"coal"]:
		for st in CraftItems.stacks(s.workshop.rack, id):
			CraftItems.remove(s.workshop.rack, id, st.qty, st.grade)
		for st in CraftItems.stacks(s.inventory, id):
			CraftItems.remove(s.inventory, id, st.qty, st.grade)
	CraftItems.add(s.inventory, &"iron_ore", 2)
	CraftItems.add(s.workshop.rack, &"iron_ore", 4)
	CraftItems.add(s.workshop.rack, &"coal", 3)
	var run := s.start_run(&"boughsteel_billets")
	var option := run.manual_option()
	check(option.ok, "the first step can start with ore in both places: %s" % option.get("reason", ""))
	var before := s.store.count(&"iron_ore")
	run.begin_manual()
	check(s.store.count(&"iron_ore") < before, "it took ore")
	check(CraftItems.count(s.inventory, &"iron_ore") == 0 or CraftItems.count(s.workshop.rack, &"iron_ore") < 4, "drawing on both places as needed")


func test_sintering_has_no_draught_for_now() -> void:
	var cfg := load("res://data/config/crafting/sintering.tres") as SinteringConfig
	check(cfg != null and not cfg.draught, "the sintering draught is off by default")
