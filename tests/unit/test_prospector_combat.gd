extends TestCase
## R4 (Stalker, Dec 15: "we need to unequip the prospector when combat starts, currently if you
## have it out on battle start it'll keep displaying"): a fight puts the prospector away (the sword
## comes out), its cone, pulse, symbols, HUD line and controls hint go and it can't scan; after the
## fight it can be picked and used again as usual.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]

var world: World
var combat: CombatFeature


func _make_world() -> Node:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(4, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	combat = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	return world.features.get_node("Prospector")


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	world = null
	await get_tree().process_frame


func _select(id: StringName) -> void:
	var belt := world.context.tools
	belt.select(belt.index_of(belt.find(id)))


func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame


func test_combat_puts_the_prospector_away_and_hides_its_display() -> void:
	var feature := _make_world()
	await physics_frames(2)
	_select(&"prospector")
	await _frames()
	var view: ProspectorView = feature._view
	check(view.show_aim, "the aim cone shows with the prospector out")
	check(feature.scan(Vector2.RIGHT) != null, "it scans out of combat")
	check(feature._panel.visible, "its HUD line shows")
	check(world.hud.controls_text().contains("scan"), "its controls hint shows")
	# An aware runt walks into Rascal: the fight starts with the prospector in hand.
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(6, 2), true)
	combat.start_combat_from_enemy(runt)
	await _frames()
	check(combat.in_combat, "combat started")
	var held := world.context.tools.selected()
	check(held != null and held.def.id == &"sword", "the prospector was put away and the sword came out (%s)" % (held.def.id if held else &"-"))
	check(feature.selected_prospector() == null, "no prospector in hand")
	check(not view.show_aim, "no aim cone in combat")
	check(view._reading == null, "the scan pulse stopped")
	check(feature._symbols.shown.is_empty(), "no ore symbols over Rascal")
	check(not feature._panel.visible, "no prospector HUD line")
	check(not world.hud.controls_text().contains("scan"), "no prospector controls hint")
	# Even if it ends up in hand during the fight, it stays dark and can't scan.
	world.context.tools.select(world.context.tools.index_of(world.context.tools.find(&"prospector")))
	await _frames()
	check(not view.show_aim and not feature._panel.visible, "still nothing shows in combat")
	check(feature.scan(Vector2.RIGHT) == null, "no scans in combat")
	_select(&"sword")
	# The fight ends: the prospector stays put away until picked, then works as normal.
	combat.encounter.finish(Encounter.Outcome.ESCAPED)
	# The runt leaves, so it can't start a second fight while the test waits.
	combat.enemies.erase(runt)
	runt.queue_free()
	await _frames()
	check(not combat.in_combat, "combat over")
	check(feature.selected_prospector() == null, "it stays put away after the fight")
	_select(&"prospector")
	await get_tree().create_timer(world.context.tools.selected().def.swing_interval + 0.05).timeout
	await _frames()
	check(not combat.in_combat, "no second fight")
	check(view.show_aim and feature._panel.visible, "picked again: cone and HUD line back")
	check(feature.scan(Vector2.LEFT) != null, "and it scans again")
	await _cleanup()


func test_put_away_without_a_sword_takes_the_next_tool() -> void:
	var belt := ToolBelt.starting_kit()  # pickaxe and prospector, no sword
	belt.select(1)
	var other: ToolInstance = load("res://features/prospector/prospector_feature.gd")._replacement(belt)
	check(other != null and other.def.id == &"basic_pickaxe", "the pickaxe when there is no sword")
	var sword_belt := ToolBelt.starting_kit()
	sword_belt.add(ToolInstance.new(Defs.item(&"sword")))
	check_eq(load("res://features/prospector/prospector_feature.gd")._replacement(sword_belt).def.id, &"sword", "the sword first when carried")
	var lone := ToolBelt.new()
	lone.add(ToolInstance.new(Defs.item(&"prospector")))
	check(load("res://features/prospector/prospector_feature.gd")._replacement(lone) == null, "nothing else to hold: it stays (and stays dark)")
