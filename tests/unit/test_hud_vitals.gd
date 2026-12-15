extends TestCase
## S01: vitals and status buildup final pass. Buildup lives inside the health bar (never its own
## bar), the advanced pulse respects reduced effects, every status has a text equivalent, and the
## R3 icon crosswalk keeps its provisional entries marked.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := ["#######", "#.....#", "#######"]

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(3, 1)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func test_r3_crosswalk() -> void:
	for pair in [[&"freeze", "frost"], [&"burning", "fire"], [&"lightning", "lightning"]]:
		check_eq(StatusCatalog.icon_path(pair[0]), "res://assets/ui/status/status_%s.png" % pair[1], "%s confirmed" % pair[0])
		check(not StatusCatalog.is_provisional(pair[0]), "%s not provisional" % pair[0])
	var provisional := { &"hungry": "fork_knife", &"starving": "stomach", &"thirsty": "drop", &"parched": "drop_cracked",
		&"winded": "face_sweat", &"exhausted": "zz", &"burdened": "backpack", &"bleeding": "drop_red_bubbles",
		&"poisoned": "skull_cloud", &"stunned": "stunned_stars", &"restrained": "rope", &"well_fed": "apple",
		&"rested": "bed" }
	for id: StringName in provisional:
		check_eq(StatusCatalog.icon_path(id), "res://assets/ui/status/status_%s.png" % provisional[id], "%s icon" % id)
		check(StatusCatalog.is_provisional(id), "%s stays provisional" % id)
	for id in [&"incapacitated", &"shimmer_guard", &"shimmerbreak"]:
		check(StatusCatalog.icon_texture(id) == null and StatusCatalog.def(id).placeholder, "%s is a placeholder" % id)
		check(not StatusCatalog.is_provisional(id), "%s has no mapping to be provisional about" % id)
	check_eq(UiStatusOverlay.short_label("Shimmer Guard"), "SG", "placeholder label")
	check_eq(UiStatusOverlay.short_label("Incapacitated"), "In", "placeholder label")


func test_advanced_pulse_stops_with_reduced_effects() -> void:
	var was := AccessibilitySettings.reduced_effects()
	var persist := AccessibilitySettings.persist
	AccessibilitySettings.persist = false
	AccessibilitySettings.set_reduced_effects(false)
	var adv := StatusSet.Severity.ADVANCED
	check(absf(UiStatusOverlay.stripe_alpha(adv, 0.0) - UiStatusOverlay.stripe_alpha(adv, 0.3)) > 0.05, "pulses")
	AccessibilitySettings.set_reduced_effects(true)
	check_eq(UiStatusOverlay.stripe_alpha(adv, 0.0), UiStatusOverlay.stripe_alpha(adv, 0.3), "steady with reduced effects")
	check_eq(UiStatusOverlay.stripe_alpha(StatusSet.Severity.STANDARD, 0.3), UiStatusOverlay.BAR_ALPHA, "standard never pulses")
	AccessibilitySettings.set_reduced_effects(was)
	AccessibilitySettings.persist = persist


func test_buildup_is_inside_the_health_bar_with_a_text_equivalent() -> void:
	_make_world()
	await physics_frames(3)
	var hud := (world.features.get_node(^"Survival") as SurvivalFeature).hud_panel
	var stats := (world.features.get_node(^"Survival") as SurvivalFeature).stats
	stats.statuses.put(StatusCatalog.FREEZE, 45, StatusSet.Severity.STANDARD, 1, 30, 60)
	await get_tree().process_frame
	await get_tree().process_frame
	var bars := hud.find_children("*", "UiResourceBar", true, false).filter(
		func(b: Node) -> bool: return not (b as UiResourceBar).bare)
	check_eq(bars.size(), 4, "health, mana, food and water only: no standalone status bars")
	var health := hud.status_overlay.get_parent() as UiResourceBar
	check(health != null and health.kind == &"health", "overlay sits in the health bar")
	check(health.tooltip_text.contains("Frost: standard (buildup 45)"), "tooltip names the status (%s)" % health.tooltip_text)
	stats.statuses.clear()
	await _cleanup()
