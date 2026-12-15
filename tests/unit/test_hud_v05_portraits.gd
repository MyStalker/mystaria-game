extends TestCase
## v05 painted HUD, checkpoint 3 (Morrie's handoff; Stalker, Dec 15: "No more big bars across the
## scene. Rascal's portrait shows in the top left with some smaller, minimalistic bars that have no
## text unless moused over."): the top-left vitals plate, values only on hover or focus, the
## initiative injury fill and its separate status strip, and the under-feet HP / Mana bars on
## visible combatants only.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"############",
	"#..........#",
	"#..........#",
	"#..........#",
	"############",
]

var world: World
var feature: CombatFeature


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _survival() -> SurvivalFeature:
	return world.features.get_node(^"Survival") as SurvivalFeature


## Starts a fight with one runt two tiles from Rascal and waits for his turn.
func _fight() -> EnemyActor:
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(4, 2))
	await physics_frames(3)
	feature.start_combat_from_enemy(runt)
	for i in 600:
		if feature.is_player_turn() and not feature.is_busy():
			break
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	return runt


func _portrait_for(c: Combatant) -> UiInitiativePortrait:
	for cell in feature.hud._portraits.get_children():
		if cell.get_meta(&"combatant") == c:
			return cell.get_node("Portrait") as UiInitiativePortrait
	return null


func test_vitals_sit_top_left_and_the_big_bars_are_gone() -> void:
	_make_world()
	await physics_frames(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var v := _survival().hud_panel
	var screen := v.get_viewport_rect().size
	check(v.vitals_plate is UiHudPlate and v.survival_plate is UiHudPlate, "vitals on the v05 washed plates")
	check(v.vitals_plate.get_global_rect().position.x < 40.0 and v.vitals_plate.get_global_rect().position.y < 40.0,
			"vitals plate at the top left (%s)" % v.vitals_plate.get_global_rect())
	check(v.portrait.portrait_texture == UiInitiativePortrait.rascal_crop() and v.portrait.party,
			"Rascal's v05 crop in the party frame")
	check_eq(v.level_badge.text, str(HeroSheet.get_persistent().level), "level badge")
	for stat: StringName in [&"health", &"mana", &"food", &"water"]:
		var bar := v._bars[stat] as Control
		check(bar is UiHudVitalBar, "%s is a slim vital bar" % stat)
		check(bar.size.y <= SurvivalHud.BAR_HEIGHT + 0.5, "%s bar is slim (%.0f px)" % [stat, bar.size.y])
	# Nothing big left at the bottom left: no resource bar of the HUD there, none 26 px tall.
	for n in world.hud.find_children("*", "UiResourceBar", true, false):
		var b := n as UiResourceBar
		if not b.is_visible_in_tree() or b.bare:
			continue
		var r := b.get_global_rect()
		check(not (r.position.x < screen.x * 0.25 and r.position.y > screen.y * 0.5), "no bar at the bottom left (%s)" % b.name)
	check(v.get_global_rect().end.y < screen.y * 0.3, "the whole vitals column stays in the top part of the screen")
	await _cleanup()


func test_hover_shows_values_and_idle_shows_none() -> void:
	_make_world()
	await physics_frames(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var v := _survival().hud_panel
	for stat: StringName in v._bars:
		var b := v._bars[stat] as UiHudVitalBar
		check(not b.value_shown() and not b.name_plate().visible, "%s idle: no text" % stat)
	var health := v._bars[&"health"] as UiHudVitalBar
	health.set_pointer_over(true)
	await get_tree().process_frame
	await get_tree().process_frame
	check(health.value_shown(), "hovered: the value shows on the bar")
	var label := health.get_node(^"ValueText") as Label
	check(label != null and label.text.contains("/") and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER,
			"the value is centred on the bar (%s)" % (label.text if label else ""))
	var plate := health.name_plate()
	check(plate.visible and (plate.get_node(^"Name") as Label).text == "Health", "just the name in the small plate")
	check(not (v._bars[&"mana"] as UiHudVitalBar).value_shown(), "other bars stay text-free")
	check(health.tooltip_text.begins_with("Health") and health.get_tooltip(Vector2.ZERO) == "",
			"no tooltip pops up over the plate (the text equivalent is kept)")
	health.set_pointer_over(false)
	await get_tree().process_frame
	check(not health.value_shown() and not plate.visible, "pointer gone: no text again")
	# Keyboard focus: value on the bar, the plate anchored beside it.
	var mana := v._bars[&"mana"] as UiHudVitalBar
	mana.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	check(mana.value_shown() and mana.name_plate().visible, "keyboard focus shows the value and the name")
	var mr := mana.get_global_rect()
	var pr := mana.name_plate().get_global_rect()
	check(pr.position.x >= mr.end.x - 0.5 and absf(pr.get_center().y - mr.get_center().y) < 2.0,
			"on focus the plate sits beside the bar (%s vs %s)" % [pr, mr])
	mana.release_focus()
	await get_tree().process_frame
	check(not mana.value_shown() and not mana.name_plate().visible, "focus gone: no text")
	await _cleanup()


func test_injury_fill_rises_on_damage_and_falls_on_heal() -> void:
	_make_world()
	var runt := await _fight()
	var p := _portrait_for(runt.combatant)
	check(p != null, "the runt has an initiative portrait")
	if p == null:
		await _cleanup()
		return
	var pool := runt.combatant.pool
	var before := p.injury
	check_near(before, 1.0 - float(pool.get_hp()) / pool.get_max_hp(), 0.001, "fill matches the HP lost")
	pool.take_damage(4)
	await get_tree().process_frame
	check(p.injury > before, "damage raises the red (%.2f -> %.2f)" % [before, p.injury])
	check(p.injury_rect().size.y > 0.0 and is_equal_approx(p.injury_rect().end.y, UiInitiativePortrait.APERTURE.end.y),
			"the red rises from the bottom of the aperture")
	var hurt := p.injury
	pool._set_hp(pool.get_hp() + 2)
	await get_tree().process_frame
	check(p.injury < hurt, "healing lowers it again (%.2f -> %.2f)" % [hurt, p.injury])
	# Rascal: his initiative frame shows his v05 crop, and the vitals portrait follows his health.
	var me := _portrait_for(feature.encounter.player())
	check(me != null and me.portrait_texture == UiInitiativePortrait.rascal_crop() and me.portrait_id == "portrait_rascal",
			"Rascal's crop in his initiative frame")
	var v := _survival().hud_panel
	var st := _survival().stats
	st.debug_set(&"health", st.max_health() * 0.5)
	await get_tree().process_frame
	await get_tree().process_frame
	check_near(v.portrait.injury, 0.5, 0.02, "vitals portrait half red at half health")
	if me != null:
		check_near(me.injury, 0.5, 0.02, "initiative portrait agrees")
	# Name under each portrait, "Your turn" on its plate.
	var info := ""
	for cell in feature.hud._portraits.get_children():
		if cell.get_meta(&"combatant") == runt.combatant:
			info = (cell.get_node("Info") as Label).text
	check_eq(info, runt.combatant.display_name, "the name under the portrait")
	check_eq(feature.hud._banner.text, "Your turn", "turn plate")
	check(feature.hud._turn_plate is UiHudPlate and feature.hud._turn_plate.visible, "on a small washed plate")
	await _cleanup()


func test_status_strip_is_independent_of_the_injury_fill() -> void:
	_make_world()
	var runt := await _fight()
	var p := _portrait_for(runt.combatant)
	if p == null:
		check(false, "no runt portrait")
		await _cleanup()
		return
	runt.combatant.pool.take_damage(5)
	await get_tree().process_frame
	var injury := p.injury
	var rect := p.injury_rect()
	check(p.shown_statuses().is_empty(), "no strip before any buildup")
	runt.combatant.statuses.put(StatusCatalog.FREEZE, 40, StatusSet.Severity.STANDARD, 1, 30, 60)
	await get_tree().process_frame
	var shown := p.shown_statuses()
	check_eq(shown.size(), 1, "frost strip shows")
	if not shown.is_empty():
		var strip := p.status_strip_rect(0, shown[0])
		check_near(strip.size.y, UiInitiativePortrait.APERTURE.size.y * 40.0 / 60.0, 0.01, "strip height follows the buildup")
		check(is_equal_approx(strip.end.x, UiInitiativePortrait.APERTURE.end.x) and strip.size.x < 10.0,
				"a narrow strip at the aperture's right edge, not a wash over the portrait")
	check_eq(p.injury, injury, "frost leaves the injury fill alone")
	check_eq(p.injury_rect(), rect, "the injury boundary doesn't move")
	check(p.tooltip_text.contains("Frost"), "the tooltip names the status (%s)" % p.tooltip_text)
	runt.combatant.pool._set_hp(runt.combatant.pool.get_max_hp())
	await get_tree().process_frame
	check_eq(p.injury, 0.0, "full heal clears the red")
	check_eq(p.shown_statuses().size(), 1, "...and the frost strip stays")
	runt.combatant.statuses.clear()
	await _cleanup()


func test_under_feet_bars_on_visible_combatants_only() -> void:
	_make_world()
	var runt := await _fight()
	var bars := feature.foot_bars
	await get_tree().process_frame
	var drawn := bars.drawn_combatants()
	check(drawn.has(feature.encounter.player()), "Rascal has under-feet bars")
	check(drawn.has(runt.combatant), "the visible runt has them")
	check(runt.underfoot, "the runt's overhead bar steps aside in combat (no duplicate bars)")
	for e: Dictionary in bars.entries():
		if e.combatant == runt.combatant:
			var rects := CombatantFootBars.bar_rects(e.feet, 1)
			check(rects[0].position.y > runt.global_position.y, "bars below the body, under the feet")
			check_near(e.hp, float(runt.combatant.pool.get_hp()) / runt.combatant.pool.get_max_hp(), 0.001, "HP share")
	# Fog: an unseen body (the visibility feature hides it) gets no bars.
	runt.visible = false
	bars._process(0.0)
	check(not bars.drawn_combatants().has(runt.combatant), "no bars drawn through fog")
	check(bars.drawn_combatants().has(feature.encounter.player()), "Rascal keeps his")
	runt.visible = true
	bars._process(0.0)
	check(bars.drawn_combatants().has(runt.combatant), "back in sight, bars back")
	await _cleanup()


func test_empty_mana_track_when_a_combatant_has_no_mana() -> void:
	_make_world()
	var runt := await _fight()
	var bars := feature.foot_bars
	runt.combatant.pool = ResourcePool.new(runt.combatant.pool.get_max_hp(), 0)
	bars._process(0.0)
	var found := false
	for e: Dictionary in bars.entries():
		if e.combatant == runt.combatant:
			found = true
			check(not e.has_mana, "no Mana value")
			check_eq(e.mp, 0.0, "an empty track, not a made-up number")
		elif e.combatant == feature.encounter.player():
			check(e.has_mana and e.mp > 0.0, "Rascal's own mana shows")
	check(found, "the runt still has its bars")
	await _cleanup()


func test_food_and_water_fade_in_real_combat_while_health_stays() -> void:
	_make_world()
	await physics_frames(3)
	await get_tree().process_frame
	var v := _survival().hud_panel
	var y := (v._bars[&"health"] as Control).get_global_rect().position.y
	await _fight()
	check(v.combat_layout, "combat switched the vitals to the combat layout")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < (SurvivalHud.COMBAT_FADE_SECONDS + 0.3) * 1000.0:
		await get_tree().process_frame
	check_eq(v.row_opacity(&"food"), 0.0, "food faded out")
	check(not v.survival_plate.is_visible_in_tree(), "the food and water plate folded away")
	check_near((v._bars[&"health"] as Control).get_global_rect().position.y, y, 0.5, "health never moved")
	await _cleanup()
