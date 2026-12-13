extends TestCase
## Smithing expansion: heavy Adamantite workpieces in the existing minigames. Adamantite has
## manipulation_speed 0.5 and mass_multiplier 2.0 (materials.tres); Boughsteel is the reference
## and must behave exactly as before.

const FORGE := preload("res://features/crafting/minigames/forging/minigame.tres")
const QUENCH := preload("res://features/crafting/minigames/quenching/minigame.tres")
const CAST := preload("res://features/crafting/minigames/casting/minigame.tres")
const ASSEMBLE := preload("res://features/crafting/minigames/assembly/minigame.tres")


func _open(def: CraftMinigameDef, recipe: StringName, step: StringName) -> CraftMinigame:
	var ctx := CraftBench.context(recipe, step, {"seed": 7})
	return CraftBench.open(def.scene, ctx, self)


func test_forging_an_adamantite_piece_is_slower_in_the_tongs() -> void:
	var b := _open(FORGE, &"boughsteel_hammer", &"forge") as ForgingMinigame
	var a := _open(FORGE, &"adamantite_hammer", &"forge") as ForgingMinigame
	check_near(a.tongs_seconds(), b.tongs_seconds() * 2.0, 0.0001, "the tongs carry a heavy piece at half speed")
	check_near(a.sway_speed(), b.sway_speed() * 0.5, 0.0001, "it sways at half speed")
	check_near(b.tongs_seconds(), b.cfg.tongs_seconds, 0.0001, "Boughsteel is unchanged")
	b.queue_free()
	a.queue_free()


func test_quenching_an_adamantite_head_is_heavy_and_half_speed() -> void:
	var b := _open(QUENCH, &"boughsteel_hammer", &"quench") as QuenchingMinigame
	var a := _open(QUENCH, &"adamantite_hammer", &"quench") as QuenchingMinigame
	check_near(a.mass, b.mass * 2.0, 0.0001, "the head has twice the mass")
	check_near(a.inertia, b.inertia * 2.0, 0.0001, "and twice the resistance to turning")
	check_near(b.block_mass(), b.cfg.block_mass, 0.0001, "Boughsteel blocks are unchanged")
	for g: QuenchingMinigame in [b, a]:
		g.grab(g.block_world(0))
		g.set_turn(1)
	var t0b := b.theta_target
	var t0a := a.theta_target
	for i in 30:
		b.advance(1.0 / 60.0)
		a.advance(1.0 / 60.0)
	check_near(a.theta_target - t0a, (b.theta_target - t0b) * 0.5, 0.01, "A and D turn it at half speed")
	b.queue_free()
	a.queue_free()


func test_a_heavy_crucible_lags_and_keeps_moving() -> void:
	var b := _open(CAST, &"boughsteel_billets", &"cast") as CastingMinigame
	var a := _open(CAST, &"adamantite_billets", &"cast") as CastingMinigame
	var start := a.crucible_pos
	for g: CastingMinigame in [b, a]:
		g.aim_pos = g.crucible_pos + Vector2(300, 0)
	for i in 12:
		b.advance(1.0 / 60.0)
		a.advance(1.0 / 60.0)
	var moved_b := b.crucible_pos.x - start.x
	var moved_a := a.crucible_pos.x - start.x
	check(moved_a < moved_b * 0.6, "the Adamantite crucible gets going more slowly (%.1f vs %.1f px)" % [moved_a, moved_b])
	check(a.crucible_vel.x > 0.0, "and it carries momentum")
	check(a.flow_ramp < b.flow_ramp * 0.51, "tilting it to pour is half speed")
	b.queue_free()
	a.queue_free()


func test_driving_a_heavy_head_takes_more_blows() -> void:
	var b := _open(ASSEMBLE, &"boughsteel_hammer", &"assemble") as AssemblyMinigame
	var a := _open(ASSEMBLE, &"adamantite_hammer", &"assemble") as AssemblyMinigame
	check_near(a.drive_full, b.drive_full * 0.5, 0.0001, "each blow drives a twice-as-heavy head half as far")
	b.queue_free()
	a.queue_free()


func test_forging_blows_wear_the_hammer() -> void:
	var s := CraftSession.standalone({"rules": CraftRules.load_default(true)})
	CraftItems.add(s.inventory, &"boughsteel_billet", 2, CraftGrade.S)
	var recipe := s.catalog.recipe(&"boughsteel_hammer")
	var ctx := s.build_context(recipe, recipe.step(&"forge"))
	var game := CraftBench.open(FORGE.scene, ctx, self) as ForgingMinigame
	var before: float = ctx.tool_condition(&"hammer").durability
	game.select_tool(&"hammer", &"standard")
	game.aim = Vector2(game.wp.columns * 0.5, game.wp.rows * 0.5)
	game.strike()
	check(ctx.tool_condition(&"hammer").durability < before, "a blow costs the hammer durability (%.1f of %.1f)" % [ctx.tool_condition(&"hammer").durability, before])
	game.queue_free()
