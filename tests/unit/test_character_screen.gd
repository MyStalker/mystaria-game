extends TestCase
## N03: the Hero and Professions pages of the pack window. Every number they show must be the
## game's own (HeroSheet, CombatRules, CarryLoad, CraftProgress); the breakdowns must add up to it;
## only implemented professions appear; and the Hero page only reads (spending points happens on
## the Level Up page, tests/unit/test_level_up.gd).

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


func _cfg() -> InventoryConfig:
	return load(Inventory.CONFIG_PATH)


static func _num(text: String) -> float:
	return float(text.replace("+", "").replace(" lb", "").replace(",", ""))


# --- HeroStats ------------------------------------------------------------------------------

func test_derived_values_are_the_rules_own() -> void:
	for lvl in [1, 3, 5]:
		var h := HeroSheet.benchmark(lvl)
		var rows := HeroStats.derived(h, _cfg())
		var by := {}
		for r in rows:
			by[r.id] = r
		check_eq(rows.map(func(r: Dictionary) -> StringName: return r.id), HeroStats.DERIVED_ORDER, "every derived number, in order")
		check_eq(int(by[&"health"].value), h.max_hp(), "L%d health is HeroSheet.max_hp" % lvl)
		check_eq(int(by[&"damage"].value), h.raw_hit(), "L%d damage is HeroSheet.raw_hit" % lvl)
		check_eq(int(by[&"attack"].value), h.attack_bonus(), "L%d attack bonus" % lvl)
		check_eq(int(by[&"agility"].value), h.agility(), "L%d agility" % lvl)
		check_eq(int(by[&"defense"].value), CombatRules.defense_target(h.agility(), 0), "L%d defense" % lvl)
		check_eq(int(by[&"armor"].value), h.armor_rating(), "L%d armor" % lvl)
		check_near(float(by[&"carry"].value), CarryLoad.capacity_for(h, _cfg()), 0.001, "L%d carrying capacity" % lvl)
		check_eq(int(by[&"mana"].value), h.max_mp(), "L%d mana is HeroSheet.max_mp" % lvl)
		check_eq(int(by[&"mana"].value), [19, 20, 21, 22, 24][lvl - 1], "L%d mana matches the benchmark table" % lvl)


func test_breakdowns_add_up() -> void:
	for lvl in [1, 2, 4, 5]:
		var h := HeroSheet.benchmark(lvl)
		for r in HeroStats.derived(h, _cfg()):
			if r.id in [&"attack", &"agility"]:
				continue  # attribute sums turned into a bonus; checked below
			var sum := 0.0
			for p: Array in r.parts:
				sum += _num(p[1])
			check_eq(floori(sum + 0.0001), int(r.value), "L%d %s parts add up (%s)" % [lvl, r.id, sum])


func test_attribute_bonus_sums_reproduce_the_rule() -> void:
	# The breakdown shows STR + DEX/2 (and END + DEX/2); the rule turns that sum into the bonus.
	for s in [5.0, 13.0, 19.0, 25.0, 40.0, 210.0]:
		for d in [0.0, 5.0, 11.0, 30.0]:
			var h := HeroSheet.new()
			h.str_attr = s
			h.end_attr = s
			h.dex_attr = d
			var att := HeroStats._attack(h)
			var shown := _num(att.parts[0][1]) + _num(att.parts[1][1])
			check_eq(CombatRules.attack_attribute_bonus(shown, 0.0), h.attack_bonus(), "attack parts give the rule's bonus (STR %s DEX %s)" % [s, d])
			var agi := HeroStats._agility(h)
			shown = _num(agi.parts[0][1]) + _num(agi.parts[1][1])
			check_eq(CombatRules.agility_attribute_bonus(shown, 0.0), h.agility(), "agility parts give the rule's bonus (END %s DEX %s)" % [s, d])


func test_next_bonus_lines_come_from_the_rule() -> void:
	var h := HeroSheet.benchmark(1)  # STR 13, DEX 5: sum 15.5 gives +0
	var att := HeroStats._attack(h)
	check_eq(att.per_point.size(), 2, "one line per feeding attribute")
	check(String(att.per_point[0]).begins_with("Next +1 at Strength "), att.per_point[0])
	var need := int(String(att.per_point[0]).get_slice(" ", 4))
	var probe := HeroStats.copy(h)
	probe.str_attr = need
	check_eq(probe.attack_bonus(), 1, "the named Strength gives +1")
	probe.str_attr = need - 1
	check_eq(probe.attack_bonus(), 0, "one less does not")
	var capped := HeroSheet.new()
	capped.str_attr = 400.0
	check_eq(HeroStats._attack(capped).per_point, ["Highest bonus reached"] as Array[String], "the cap says so")


func test_attributes_list_what_they_feed() -> void:
	var attrs := HeroStats.attributes(HeroSheet.benchmark(1), _cfg())
	var by := {}
	for a in attrs:
		by[a.id] = a
	check_eq(attrs.size(), 5, "five attributes")
	check(by[&"end"].feeds.has("Health") and by[&"end"].feeds.has("Carrying capacity"), "END feeds health and carrying")
	check(by[&"str"].feeds.has("Weapon damage") and by[&"str"].feeds.has("Attack bonus"), "STR feeds damage and attack")
	check(by[&"dex"].feeds.has("Agility") and by[&"dex"].feeds.has("Defense"), "DEX feeds agility and defense")
	check(not by[&"str"].feeds.has("Mana"), "Strength does not feed mana")
	check(by[&"end"].feeds.has("Mana"), "Endurance feeds mana (natural MP)")
	check_eq(by[&"skl"].feeds, ["Training points (allocated points only)"] as Array[String], "Skill feeds the TP budget, no derived number")


# --- ProfessionSummary ----------------------------------------------------------------------

func test_profession_summary_reads_progress() -> void:
	var rules := CraftRules.load_default()
	var catalog := CraftCatalog.load_default()
	var progress := CraftProgress.new()
	var recipe := catalog.recipe(&"boughsteel_pickaxe")
	var step := recipe.step(&"forge")
	progress.award_manual(rules, catalog, recipe, step, CraftGrade.B)
	var top := rules.records_xp.xp_paid_at(step.xp_value, CraftGrade.S)
	var rows := ProfessionSummary.recipes(&"blacksmithing", progress, rules, catalog)
	check(not rows.is_empty(), "blacksmithing recipes listed")
	var pick: Dictionary = {}
	for r in rows:
		if r.id == &"boughsteel_pickaxe":
			pick = r
	check(not pick.is_empty(), "pickaxe recipe listed")
	var forge: Dictionary = {}
	for s: Dictionary in pick.steps:
		check(s.xp_value > 0, "only steps worth XP are listed")
		if s.id == &"forge":
			forge = s
	check_eq(forge.best, "B", "best grade reached by hand")
	check_eq(forge.xp_left, top - rules.records_xp.xp_paid_at(step.xp_value, CraftGrade.B), "XP an improvement would still pay")
	# Repeating B pays nothing, so nothing changes; reaching S empties the step.
	check_eq(progress.award_manual(rules, catalog, recipe, step, CraftGrade.B), 0, "a repeat pays nothing")
	progress.award_manual(rules, catalog, recipe, step, CraftGrade.S)
	for r in ProfessionSummary.recipes(&"blacksmithing", progress, rules, catalog):
		for s: Dictionary in r.steps:
			if r.id == &"boughsteel_pickaxe" and s.id == &"forge":
				check_eq(s.xp_left, 0, "top grade: nothing left")
	var tiers := ProfessionSummary.tiers(&"blacksmithing", progress, rules, catalog)
	check(not tiers.is_empty(), "tier guide")
	check_eq(tiers[0].first_level, 1, "first tier starts at level 1")
	check_eq(tiers[0].last_level, rules.records_xp.levels_per_tier, "and spans the configured levels")
	check_eq(tiers[0].earned, progress.tier_xp(&"blacksmithing", tiers[0].id), "XP earned in the tier")
	check(ProfessionSummary.is_crafting(&"blacksmithing"), "blacksmithing is a crafting profession")
	check(not ProfessionSummary.is_crafting(&"mining"), "mining is not")


func test_crafting_track_never_shows_a_full_bar_early() -> void:
	var rules := CraftRules.load_default()
	var catalog := CraftCatalog.load_default()
	var progress := CraftingFeature.progress()
	var saved: Dictionary = progress.xp.duplicate(true)
	progress.xp = {}
	var per: float = progress.level_info(rules, catalog).xp_per_level
	if per > 1.0:
		# Just short of the next level: the bar must not read as full.
		progress.xp = {&"blacksmithing": {rules.records_xp.tier_order[0]: int(floor(per))}}
		var info := progress.level_info(rules, catalog)
		var t: Dictionary = XpTracks.track(&"blacksmithing")
		if info.level == 1:
			check(t.into < t.needed, "%d / %d before level 2" % [t.into, t.needed])
	progress.xp = saved


# --- Pages ----------------------------------------------------------------------------------

func test_hero_page_shows_rule_values_and_breakdown() -> void:
	_make_world()
	await physics_frames(2)
	var window := world.hud.inventory_window
	window.visible = true
	window.show_page(1)
	await physics_frames(2)
	check_eq(window.current_page(), 1, "hero page open")
	check(window.hero_page.visible and not window.professions_page.visible, "only the hero page shows")
	var hero := HeroSheet.get_persistent()
	var health_row: Button = window.hero_page.stat_rows[&"health"]
	check_eq(health_row.get_meta("value").text, str(hero.max_hp()), "health row shows HeroSheet.max_hp")
	check(window.hero_page.detail_text().contains("Endurance"), "health breakdown names Endurance")
	(window.hero_page.stat_rows[&"damage"] as Button).emit_signal("pressed")
	await physics_frames(1)
	check_eq(window.hero_page.selected, &"damage", "pressing a row selects it")
	window.hero_page.select(&"attack")
	var lit := window.hero_page.stat_rows.keys().filter(func(k: StringName) -> bool: return (window.hero_page.stat_rows[k] as Button).button_pressed)
	check_eq(lit, [&"attack"], "only the selected row is lit")
	window.hero_page.select(&"damage")
	var detail: String = window.hero_page.detail_text()
	check(detail.contains("Weapon rating") and detail.contains(str(hero.raw_hit())), "damage breakdown: " + detail)
	check_eq(window.hero_page.xp_bar.track.get("id"), &"combat", "combat XP on the hero page")
	await _cleanup()


func test_hero_page_has_no_spending_controls() -> void:
	_make_world()
	await physics_frames(2)
	var window := world.hud.inventory_window
	window.visible = true
	check(window.page_tabs[HudInventoryWindow.PAGE_LEVEL_UP].text.begins_with("Level up"), "spending lives on the Level up tab")
	window.show_page(1)
	await physics_frames(2)
	var buttons := window.hero_page.find_children("*", "Button", true, false)
	check_eq(buttons.size(), HeroStats.DERIVED_ORDER.size(), "the hero page's only buttons are the derived-number rows")
	for b: Button in buttons:
		check(not b.disabled, "no greyed-out controls")
	for n in window.hero_page.find_children("*", "SpinBox", true, false):
		check(false, "no attribute spinners")
	await _cleanup()


func test_professions_page_lists_implemented_professions() -> void:
	_make_world()
	await physics_frames(2)
	MiningFeature.persistent_xp = 130
	var window := world.hud.inventory_window
	window.visible = true
	window.show_page(2)
	await physics_frames(2)
	var page := window.professions_page
	var want := XpTracks.all().filter(func(t: Dictionary) -> bool: return t.kind == &"skill").map(func(t: Dictionary) -> StringName: return t.id)
	var shown := page.tiles.filter(func(b: Button) -> bool: return b.visible).map(func(b: Button) -> StringName: return b.get_meta("id"))
	check_eq(shown, want, "one tile per implemented profession, in track order")
	check(not shown.has(&"combat"), "combat is on the hero page, not a profession")
	page.select(&"mining")
	check(page.detail_text().contains("Level 2"), "mining detail shows its level")
	check(not page.detail_text().contains("Step records"), "mining has no crafting records")
	page.select(&"blacksmithing")
	var detail := page.detail_text()
	check(detail.contains("Tiers") and detail.contains("Step records"), "blacksmithing shows tiers and records")
	check(detail.contains("Boughsteel pickaxe"), "records list the recipes")
	await _cleanup()
