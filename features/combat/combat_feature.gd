class_name CombatFeature
extends Node
## Seamless tactical combat on the existing map (Assignment 002, Milestone 1).
##
## Overworld: the sword (tool slot 3) swings with the left mouse button. A swing that reaches an
## enemy resolves the opening attack once, after the swing finishes. A hit starts tactical combat
## (ambush turn if the target was unaware); a miss only alerts the target. Unaware enemies notice
## Rascal when he stays close and in sight; an aware enemy walks over and starts ordinary combat.
##
## Tactical: same map, same tiles. Rascal snaps to his 5-ft cell, WASD/mining/support input stops,
## the survival HUD switches to its combat layout and sprint regeneration pauses. Ground clicks move
## (path and allowance preview); a selected action's targeting overrides movement; Space or End Turn
## ends the turn; Esc/right click cancels targeting. Enemies not in the fight freeze and join when
## they actually see a combatant. End Combat appears when every foe is down or none can see Rascal;
## disengaged enemies are stunned for 0.5 s. Reaching the expedition exit always escapes.
##
## Cave-ins during combat: a warning falls at the end of Rascal's next complete turn (he always gets
## one full turn to respond). Breaking a load-bearing support (Support action) collapses at once.
##
## Rules live in core/combat (Encounter, CombatRules, CombatAI); this node is input + presentation.

const GROUP := &"combat"
const CONFIG_PATH := "res://data/combat/combat_config.tres"
const ENEMY_DIR := "res://data/combat/enemies/"
const TacticalOverlay := preload("res://features/combat/tactical_overlay.gd")
const CombatHud := preload("res://features/combat/combat_hud.gd")
## Seconds within which a restarted fight inherits Rascal's spent attack/movement (one round).
const RESET_GUARD_SECONDS := 6.0
## Launch flag for the repeatable scenario (see docs/COMBAT_M1_PLAN.md).
const TEST_FLAG := "--combat-test"
const TEST_DICE_SEED := 7
## Launch flag for the Milestone 2 scenario: a runt pair, a miner and a hunter (docs/COMBAT_M2_PLAN.md).
const BOUNTY_TEST_FLAG := "--bounty-test"
const EnemySpawner := preload("res://features/combat/enemy_spawner.gd")

static var _scenario_spawned := false
## Session switch for natural expedition spawns (the headless test runner turns it off so older
## tests keep their empty caves; spawning tests turn it back on).
static var natural_spawns := true

var config: CombatConfig
var context: WorldContext
var hero: HeroSheet
var survival: Node
var structure: Node
## EnvironmentFeature (liquids, ice, steam/smoke, reservoir); optional.
var environment: Node
var enemies: Array[EnemyActor] = []
var encounter: Encounter
## Rascal opened or closed his lantern this turn (once per turn in combat). See lantern_toggle_blocked.
var lantern_toggled_this_turn := false
var in_combat := false
var selected_action: StringName = &""
var highlighted: Combatant
var overlay: Node2D
var hud: Control
## v05: small HP / Mana bars under every visible combatant's feet during tactical combat.
var foot_bars: CombatantFootBars
## Combat dice seed; each encounter uses seed + counter so a scenario replays identically.
var dice_seed := TEST_DICE_SEED
var encounter_count := 0
## Tests/scenarios: exact d20 results queued on the next encounter's dice.
var dice_script: Array = []
## Tests: when set, used instead of the mouse position.
var mouse_cell_override: Variant = null

var _busy := 0.0
var _swing_t := 0.0
## Recovery after an overworld swing (Stalker, 2026-12-11): Rascal stays rooted and cannot swing again.
const SWING_RECOVERY_SECONDS := 0.25
var _recovery_t := 0.0
var _swing_target: EnemyActor
## A standing lamp the current overworld swing will hit (only when no enemy is in reach).
var _swing_lamp: CaveLight
## Combatants who already took fire buildup this turn (Stalker: 50 each turn they move through fire).
var _fire_buildup_taken := {}
var _swing_visual: Node2D
var _armed: Dictionary = {}
## Individual ids are unique for the whole session (XP is awarded once per id, and the ledger is
## persistent), so the counter is static rather than per map.
static var _next_id := 1
## True between a knockout and the return to the start area.
var _knocked_out := false
## Overworld arrows in flight (and tactical tracers).
var arrows: Array[CombatArrow] = []
var ledger: BountyLedger
var _carry: Dictionary = {}
var _message := ""
var _message_t := 0.0
var _rascal_tween: Tween


func setup(ctx: WorldContext) -> void:
	# Runs in the hub too (no enemies spawn there) so captives can follow Rascal home to
	# Dame Vespera's post.
	name = "Combat"
	context = ctx
	add_to_group(GROUP)
	config = load(CONFIG_PATH)
	hero = HeroSheet.get_persistent()
	ledger = BountyLedger.get_persistent()
	if context.tools.find(&"sword") == null and not context.inventory.has_stowed_tool(&"sword") \
			and Defs.has_item(&"sword"):
		context.tools.add(ToolInstance.new(Defs.item(&"sword")))
	overlay = TacticalOverlay.new()
	overlay.name = "TacticalOverlay"
	overlay.is_visible_cell = _is_cell_visible
	context.overlay_root.add_child(overlay)
	foot_bars = CombatantFootBars.new()
	foot_bars.feature = self
	context.overlay_root.add_child(foot_bars)
	_swing_visual = SwordSwing.new()
	_swing_visual.feature = self
	context.overlay_root.add_child(_swing_visual)
	hud = CombatHud.new()
	hud.feature = self
	context.hud.add_native_child(hud)
	Events.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)
	Events.expedition_exit_requested.connect(_on_exit_requested)


func _exit_tree() -> void:
	if Events.expedition_exit_requested.is_connected(_on_exit_requested):
		Events.expedition_exit_requested.disconnect(_on_exit_requested)
	for n in [overlay, _swing_visual, hud, foot_bars]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _on_world_ready(_ctx: WorldContext) -> void:
	survival = get_tree().get_first_node_in_group(&"player_stats")
	structure = get_tree().get_first_node_in_group(&"structure")
	environment = get_tree().get_first_node_in_group(&"environment")
	var args := OS.get_cmdline_user_args()
	if args.has(TEST_FLAG) and context.kind == &"underground" and not _scenario_spawned:
		_scenario_spawned = true
		spawn_test_scenario()
	elif args.has(BOUNTY_TEST_FLAG) and context.kind == &"underground" and not _scenario_spawned:
		_scenario_spawned = true
		spawn_bounty_scenario()
	elif context.kind == &"underground" and config.spawn_enemies_in_expeditions and natural_spawns \
			and not args.has("--environment-test"):
		spawn_expedition_enemies()


## Places enemy groups for an ordinary expedition, chosen by the active bounty contract
## (features/combat/enemy_spawner.gd; PROVISIONAL tables). Deterministic per cave seed.
func spawn_expedition_enemies() -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	var spawn: Vector2i = context.terrain.metadata.get("spawn_cell", Vector2i.ZERO)
	var seed_v: Variant = context.terrain.metadata.get("seed", 0)
	var plan: Array = EnemySpawner.plan(context.terrain, spawn, ledger, hash(str(seed_v)))
	for e in plan:
		if _free_for_enemy(e.cell):
			out.append(spawn_enemy(enemy_def(e.def), e.cell))
	if not out.is_empty():
		print("Expedition enemies: %d placed" % out.size())
	return out


# --- Enemies --------------------------------------------------------------------------------

func enemy_def(id: StringName) -> EnemyDef:
	return load(ENEMY_DIR + String(id) + ".tres")


func spawn_enemy(def: EnemyDef, cell: Vector2i, aware: bool = false, id: StringName = &"") -> EnemyActor:
	var c := Combatant.from_enemy(def, id if id != &"" else StringName("%s_%d" % [def.id, _next_id]))
	_next_id += 1
	if def.unique and ledger.config.unique_kharak_ids.has(c.id):
		c.display_name = ledger.unique_name(c.id)
	c.cell = cell
	c.aware = aware
	var a := EnemyActor.new()
	a.name = String(c.id)
	a.combatant = c
	var props: Node2D = context.world.get_node_or_null("Props")
	(props if props else context.overlay_root).add_child(a)
	a.snap_to_cell()
	a.set_meta(&"notice", 0.0)
	enemies.append(a)
	return a


## Re-creates the body of a persistent captive arriving on this map with Rascal.
func spawn_captive(c: Combatant, pos: Vector2) -> EnemyActor:
	var a := EnemyActor.new()
	a.name = String(c.id)
	a.combatant = c
	a.escorting = true
	var props: Node2D = context.world.get_node_or_null("Props")
	(props if props else context.overlay_root).add_child(a)
	a.global_position = pos
	c.cell = Grid.world_to_cell(pos)
	enemies.append(a)
	return a


func actor_for(c: Combatant) -> EnemyActor:
	for a in enemies:
		if a.combatant == c:
			return a
	return null


## Fixed-seed test scenario: one test runt a few tiles from Rascal, a second one farther away for
## freeze/join checks. Placement is a deterministic search from the cave's spawn cell.
func spawn_test_scenario() -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	var spawn: Vector2i = context.terrain.metadata.get("spawn_cell", Vector2i.ZERO)
	var dist := _open_distances(spawn, 40)
	var near: Variant = _cell_at_distance(dist, 6)
	var far: Variant = _cell_at_distance(dist, 18)
	if near != null:
		out.append(spawn_enemy(enemy_def(&"runt"), near, false, &"test_runt"))
	if far != null:
		out.append(spawn_enemy(enemy_def(&"runt"), far, false, &"test_runt_far"))
	_message = "Combat test: a runt waits nearby. Select the sword (3) and strike it."
	_message_t = 8.0
	print("Combat test scenario: runts at %s and %s (dice seed %d)" % [near, far, dice_seed])
	return out


## Fixed-seed Milestone 2 scenario (launch with `-- --bounty-test`): two runts together nearby, a
## miner and a hunter farther along the cave. The runt contract is active and Rascal has his rope.
func spawn_bounty_scenario() -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	var spawn: Vector2i = context.terrain.metadata.get("spawn_cell", Vector2i.ZERO)
	var dist := _open_distances(spawn, 60)
	var picks := [[&"runt", 6, &"bt_runt_a"], [&"runt", 7, &"bt_runt_b"], [&"miner", 14, &"bt_miner"], [&"hunter", 22, &"bt_hunter"]]
	for p in picks:
		var cell: Variant = _cell_at_distance(dist, p[1])
		if cell != null:
			out.append(spawn_enemy(enemy_def(p[0]), cell, false, p[2]))
	_message = "Bounty test: incapacitate a runt, then Capture her (or press E beside her after combat)."
	_message_t = 8.0
	print("Bounty test scenario: %s (dice seed %d)" % [out.map(func(a: EnemyActor) -> String: return "%s@%s" % [a.combatant.id, a.combatant.cell]), dice_seed])
	return out


func _open_distances(start: Vector2i, max_d: int) -> Dictionary:
	var dist := { start: 0 }
	var q: Array[Vector2i] = [start]
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		if dist[c] >= max_d:
			continue
		for d in Grid.NEIGHBORS_4:
			var n: Vector2i = c + d
			if dist.has(n) or context.terrain.is_solid(n):
				continue
			dist[n] = dist[c] + 1
			q.append(n)
	return dist


func _cell_at_distance(dist: Dictionary, want: int) -> Variant:
	var best: Variant = null
	var keys := dist.keys()
	keys.sort()
	for c in keys:
		if dist[c] == want and _free_for_enemy(c):
			return c
	for c in keys:
		if dist[c] >= want and _free_for_enemy(c):
			best = c
			break
	return best


func _free_for_enemy(c: Vector2i) -> bool:
	if context.terrain.is_solid(c) or c == Grid.world_to_cell(context.rascal.global_position):
		return false
	for a in enemies:
		if a.combatant.occupies(c):
			return false
	return true


# --- Overworld ------------------------------------------------------------------------------

func rascal_cell() -> Vector2i:
	return Grid.world_to_cell(context.rascal.global_position)


func sword_selected() -> bool:
	return context.tools.selected_of_type(ToolDef.ToolType.WEAPON) != null


func swinging() -> bool:
	return _swing_t > 0.0


## True while the swing or its recovery window roots Rascal in place.
func swing_locked() -> bool:
	return _swing_t > 0.0 or _recovery_t > 0.0


## Starts an overworld sword swing. The target is chosen now and kept (original target); the
## opening attack resolves when the swing animation finishes. Returns false if no swing started.
func start_swing() -> bool:
	if in_combat or swing_locked() or not context.rascal.input_enabled:
		return false
	if _carry_active() and _carry.offensive:
		_flash_message("You already attacked a moment ago.")
		return false
	var sword := context.tools.find(&"sword")
	_swing_t = sword.def.swing_interval if sword else 0.225
	_swing_target = _pick_swing_target()
	_swing_lamp = _pick_swing_lamp() if _swing_target == null else null
	context.rascal.movement_locked = true
	Events.tool_swung.emit(&"sword", context.rascal.global_position)
	if _swing_target != null:
		context.rascal.face_toward(_swing_target.global_position)
	elif _swing_lamp != null:
		context.rascal.face_toward(_swing_lamp.global_position)
	return true


func _pick_swing_target() -> EnemyActor:
	var rc := rascal_cell()
	var mouse := _mouse_cell()
	var best: EnemyActor = null
	var best_score := -INF
	for a in enemies:
		var c := a.combatant
		if c.state != Combatant.State.ACTIVE:
			continue
		if Combatant.gap_cells(rc, 1, c.cell, c.footprint) > hero.reach_tiles():
			continue
		if not LineOfSight.clear(context.terrain, rc, c.cell):
			continue
		var dir := (a.global_position - context.rascal.global_position).normalized()
		var score := dir.dot(context.rascal.aim_direction) + (2.0 if c.occupies(mouse) else 0.0)
		if score > best_score and score > -0.2:
			best_score = score
			best = a
	return best


## A standing lamp in sword reach, in a clear line and roughly where Rascal aims, or null.
func _pick_swing_lamp() -> CaveLight:
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	if lighting == null or not lighting.has_method(&"standing_lamps"):
		return null
	var rc := rascal_cell()
	var mouse := _mouse_cell()
	var best: CaveLight = null
	var best_score := -INF
	for l: CaveLight in lighting.standing_lamps():
		if Combatant.gap_cells(rc, 1, l.cell, 1) > hero.reach_tiles():
			continue
		if not LineOfSight.clear(context.terrain, rc, l.cell):
			continue
		var dir := (l.global_position - context.rascal.global_position).normalized()
		var score := dir.dot(context.rascal.aim_direction) + (2.0 if l.cell == mouse else 0.0)
		if score > best_score and score > -0.2:
			best_score = score
			best = l
	return best


## The overworld swing lands on a lamp: an ordinary attack roll against the lamp; it does not
## start combat.
func _strike_lamp(lamp: CaveLight) -> void:
	if lamp == null or not is_instance_valid(lamp) or lamp.is_broken:
		return
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	var defense: int = lighting.config.lamp_defense if lighting != null else 5
	var enc := _new_encounter()
	var r := enc.strike_object(enc.player(), lamp.cell, Encounter.QUICK_ATTACK, "the lamp", defense,
			config.overworld_attacks_always_hit, false)
	if not r.ok:
		return
	_present_lamp_hit(lamp, r)


func _present_lamp_hit(lamp: CaveLight, r: Dictionary) -> void:
	if not r.hit:
		overlay.float_text(lamp.global_position, "Miss", Color(0.85, 0.85, 0.85))
		return
	overlay.float_text(lamp.global_position, "%d" % r.damage, Color(1, 0.95, 0.6))
	Audio.play(&"impact_soft", lamp.global_position)
	lamp.take_damage(r.damage)


func _resolve_swing() -> void:
	var target := _swing_target
	_swing_target = null
	var lamp := _swing_lamp
	_swing_lamp = null
	if target == null and lamp != null and not in_combat:
		_strike_lamp(lamp)
		return
	if target == null or in_combat or target.combatant.state != Combatant.State.ACTIVE:
		return
	var enc := _new_encounter()
	var me := enc.player()
	var t := target.combatant
	enc.add(t)
	var r := enc.resolve_opening(me, t, config.overworld_attacks_always_hit)
	if not r.hit:
		# A miss does not start tactical combat; the target notices Rascal.
		target.alert_time = 1.2
		overlay.float_text(target.global_position, "Miss", Color(0.85, 0.85, 0.85))
		return
	_enter_combat(enc, Encounter.Opening.PARTY_AMBUSH if not r.target_was_aware else Encounter.Opening.NORMAL, [target])
	_present_attack(r)


func _physics_process(delta: float) -> void:
	if context == null:
		return
	if _message_t > 0.0:
		_message_t -= delta
	_update_arrows(delta)
	if in_combat or _knocked_out:
		return
	if _swing_t > 0.0:
		_swing_t -= delta
		if _swing_t <= 0.0:
			_recovery_t = SWING_RECOVERY_SECONDS
			_resolve_swing()
			if in_combat:
				return
	elif _recovery_t > 0.0:
		_recovery_t -= delta
		if _recovery_t <= 0.0:
			_recovery_t = 0.0
			context.rascal.movement_locked = false
	_overworld_enemies(delta)


func _overworld_enemies(delta: float) -> void:
	var rc := rascal_cell()
	for a in enemies:
		var c := a.combatant
		if c.state != Combatant.State.ACTIVE:
			continue
		var def := c.def
		if a.stun_time > 0.0 or a.alert_time > 0.0:
			a.stamina.regen(c.pool, def, delta)
			continue  # stunned, or still reacting to having just noticed Rascal
		if not c.aware:
			var n: float = a.get_meta(&"notice", 0.0)
			if LineOfSight.sees(context.terrain, c.cell, rc, def.notice_tiles) and _lit(rc):
				n += delta
				if n >= def.notice_seconds:
					c.aware = true
					a.alert_time = 1.2
			else:
				n = maxf(0.0, n - delta)
			a.set_meta(&"notice", n)
			a.stamina.regen(c.pool, def, delta)
			continue
		if not LineOfSight.sees(context.terrain, c.cell, rc, c.vision_tiles) or not _lit(rc):
			a.stamina.update(c.pool, def, false)
			a.stamina.regen(c.pool, def, delta)
			continue
		if c.ranged_range > 0 and _overworld_skirmish(a, rc, delta):
			continue
		# Aware and seeing Rascal: close in (sprinting on MP while above half), then start combat.
		var step: Variant = _overworld_step(c, rc)
		var goal := a.footprint_centre(step if step != null else c.cell)
		if step == null and Combatant.gap_cells(c.cell, c.footprint, rc, 1) <= 1 \
				and a.global_position.distance_to(goal) < 2.0:
			start_combat_from_enemy(a)
			return
		var far := Combatant.gap_cells(c.cell, c.footprint, rc, 1) > 2
		_overworld_walk(a, step, goal, delta, far)


## Moves an overworld enemy toward `goal` (sprinting if its stamina allows) and keeps its cell.
func _overworld_walk(a: EnemyActor, step: Variant, goal: Vector2, delta: float, sprint_wanted: bool) -> void:
	var c := a.combatant
	var def := c.def
	var sprint := a.stamina.update(c.pool, def, sprint_wanted)
	var speed := def.overworld_speed_tiles * (def.sprint_speed_multiplier if sprint else 1.0)
	var before := a.global_position
	a.global_position = a.global_position.move_toward(goal, speed * Grid.TILE_SIZE * delta)
	a.sprinting = sprint
	if sprint:
		a.stamina.spend(c.pool, def, before.distance_to(a.global_position) / Grid.TILE_SIZE)
	else:
		a.stamina.regen(c.pool, def, delta)
	if a.global_position.distance_to(goal) > 0.5:
		a.face_toward(goal)
	if step != null and a.global_position.distance_to(goal) < Grid.TILE_SIZE * 0.5:
		c.cell = Grid.world_to_cell(a.global_position - Vector2(c.footprint - 1, c.footprint - 1) * Grid.TILE_SIZE * 0.5)


## Hunters in the overworld: with Rascal in range and a clear line they hold position (backing
## off when he is closer than their preferred range) and shoot arrows that lead his movement.
## Returns true when it handled the enemy this frame.
func _overworld_skirmish(a: EnemyActor, rc: Vector2i, delta: float) -> bool:
	var c := a.combatant
	var def := c.def
	var gap := Combatant.gap_cells(c.cell, c.footprint, rc, 1)
	if gap <= 1 or gap > c.ranged_range or not LineOfSight.clear(context.terrain, c.cell, rc):
		return false
	if gap < def.preferred_range_tiles:
		var away: Variant = _overworld_retreat(c, rc)
		if away != null:
			_overworld_walk(a, away, a.footprint_centre(away), delta, true)
	else:
		a.stamina.update(c.pool, def, false)
		a.stamina.regen(c.pool, def, delta)
		a.sprinting = false
		a.face_toward(context.rascal.global_position)
	a.shot_cooldown -= delta
	if a.shot_cooldown <= 0.0:
		a.shot_cooldown = def.shot_interval_seconds
		shoot_arrow(a)
	return true


## First step toward a nearby cell farther from Rascal that still has a clear line to him.
func _overworld_retreat(c: Combatant, rc: Vector2i) -> Variant:
	var grid := TacticalGrid.new(context.terrain)
	grid.occupants = enemies.map(func(e: EnemyActor) -> Combatant: return e.combatant)
	var r := grid.reachable(c.cell, c.footprint, 4, c)
	var best: Variant = null
	var best_d := Vector2(c.cell).distance_to(Vector2(rc)) + 0.5
	for cell in r.cost:
		var d := Vector2(cell).distance_to(Vector2(rc))
		if d > best_d and d <= c.ranged_range and LineOfSight.clear(context.terrain, cell, rc):
			best_d = d
			best = cell
	if best == null:
		return null
	var path := TacticalGrid.path_to(r, c.cell, best)
	return path[0] if not path.is_empty() else null


# --- Arrows ---------------------------------------------------------------------------------

## Looses an overworld arrow at Rascal, aimed where he will be (Ballistics.lead).
func shoot_arrow(a: EnemyActor) -> CombatArrow:
	var def := a.combatant.def
	var speed := def.arrow_speed_tiles * Grid.TILE_SIZE
	var from := a.global_position
	var r := context.rascal
	var aim := Ballistics.lead(from, r.global_position, r.velocity, speed)
	var arrow := CombatArrow.new()
	arrow.global_position = from
	arrow.velocity = (aim - from).normalized() * speed
	arrow.shooter = a
	arrow.passed = [a]
	arrow.max_distance = (a.combatant.ranged_range + 3) * Grid.TILE_SIZE
	context.overlay_root.add_child(arrow)
	arrows.append(arrow)
	a.lunge(aim, 0.6)
	Audio.play(&"pickaxe_swing", from)
	return arrow


## Tactical tracer from `from` to `to` (the roll already happened). Returns its duration.
func _arrow_tracer(from: Vector2, to: Vector2) -> float:
	var arrow := CombatArrow.new()
	arrow.visual_only = true
	arrow.global_position = from
	arrow.end_point = to
	var speed := 30.0 * Grid.TILE_SIZE / maxf(config.animation_speed_scale, 0.05)
	arrow.velocity = (to - from).normalized() * speed
	context.overlay_root.add_child(arrow)
	arrows.append(arrow)
	return from.distance_to(to) / speed


func _update_arrows(delta: float) -> void:
	for arrow in arrows.duplicate():
		if not is_instance_valid(arrow):
			arrows.erase(arrow)
			continue
		var alive: bool = arrow.advance(delta, context.terrain)
		if alive and not arrow.visual_only:
			alive = _arrow_contact(arrow)
		if not alive:
			arrows.erase(arrow)
			arrow.queue_free()


## Resolves contact with the first creature the arrow touches. Returns false if it stopped.
func _arrow_contact(arrow: CombatArrow) -> bool:
	var shooter := arrow.shooter
	if shooter == null or not is_instance_valid(shooter):
		return false
	var r := context.rascal
	if not in_combat and not arrow.passed.has(r) and arrow.global_position.distance_to(r.global_position) < CombatArrow.HIT_RADIUS:
		arrow.passed.append(r)
		if _arrow_hits_rascal(arrow):
			return false
		if in_combat:
			return false
	for e in enemies:
		if arrow.passed.has(e) or not (e.combatant.state in [Combatant.State.ACTIVE, Combatant.State.INCAPACITATED]):
			continue
		if arrow.global_position.distance_to(e.global_position) < CombatArrow.HIT_RADIUS * e.combatant.footprint:
			arrow.passed.append(e)
			if _arrow_hits_enemy(arrow, e):
				return false
	return true


## An overworld arrow reached Rascal: the hunter's opening attack (resolved once, its first-turn
## commitment spent). A hit starts combat (enemy ambush if Rascal could not see the hunter); a
## miss flies on. Returns true on a hit.
func _arrow_hits_rascal(arrow: CombatArrow) -> bool:
	var hunter := arrow.shooter
	if in_combat or hunter.combatant.state != Combatant.State.ACTIVE:
		return false
	var enc := _new_encounter()
	enc.add(hunter.combatant)
	var r := enc.resolve_opening(hunter.combatant, enc.player(), config.overworld_attacks_always_hit)
	if not r.hit:
		overlay.float_text(context.rascal.global_position, "Miss", Color(0.85, 0.85, 0.85))
		return false
	var seen := _is_cell_visible(hunter.combatant.cell)
	r.no_tracer = true
	_enter_combat(enc, Encounter.Opening.NORMAL if seen else Encounter.Opening.ENEMY_AMBUSH, [hunter])
	_present_attack(r)
	return true


## A stray overworld arrow reached another creature: it gets the hunter's attack roll. A hit stops
## the arrow and alerts the victim; a miss flies on. XP stays once per individual.
func _arrow_hits_enemy(arrow: CombatArrow, victim: EnemyActor) -> bool:
	encounter_count += 1
	var enc := Encounter.new(context.terrain, config, CombatDice.new(dice_seed + 1000 + encounter_count))
	enc.progression = hero.progression
	enc.log_line.connect(_on_log)
	var r := enc.resolve_free_attack(arrow.shooter.combatant, victim.combatant, Encounter.QUICK_ATTACK, config.overworld_attacks_always_hit)
	victim.combatant.aware = true
	if not r.hit:
		overlay.float_text(victim.global_position, "Miss", Color(0.85, 0.85, 0.85))
		return false
	victim.recoil(arrow.global_position - arrow.velocity.normalized() * 8.0)
	victim.alert_time = maxf(victim.alert_time, 0.6)
	overlay.float_text(victim.global_position, "%d" % r.damage, Color(1, 0.95, 0.6))
	Audio.play(&"impact_soft", victim.global_position)
	if r.incapacitated:
		Events.enemy_incapacitated.emit(victim.global_position)
	return true


func _overworld_step(c: Combatant, goal: Vector2i) -> Variant:
	var grid := TacticalGrid.new(context.terrain)
	grid.occupants = enemies.map(func(e: EnemyActor) -> Combatant: return e.combatant)
	var r := grid.reachable(c.cell, c.footprint, 20, c)
	var best: Variant = null
	var best_cost := 1 << 30
	for cell in r.cost:
		if Combatant.gap_cells(cell, c.footprint, goal, 1) <= 1 and r.cost[cell] < best_cost:
			best_cost = r.cost[cell]
			best = cell
	if best == null or best == c.cell:
		return null
	var path := TacticalGrid.path_to(r, c.cell, best)
	return path[0] if not path.is_empty() else null


## An aware enemy reached Rascal: ordinary initiative (no opening attack).
func start_combat_from_enemy(a: EnemyActor) -> void:
	if in_combat or _knocked_out:
		return
	var enc := _new_encounter()
	enc.add(a.combatant)
	_enter_combat(enc, Encounter.Opening.NORMAL, [a])


func _new_encounter() -> Encounter:
	encounter_count += 1
	var enc := Encounter.new(context.terrain, config, CombatDice.new(dice_seed + encounter_count))
	enc.dice.script(dice_script)
	dice_script = []
	enc.progression = hero.progression
	if environment != null:
		enc.set_environment(environment.env)  # the opening attack already sees steam and smoke
	enc.log_line.connect(_on_log)
	var pool: ResourcePool = PlayerStatsPool.new(survival.stats) if survival != null else ResourcePool.new(hero.max_hp(), hero.max_mp(), true)
	var me := Combatant.from_hero(hero, pool, config.base_move_tiles)
	me.cell = rascal_cell()
	enc.add(me)
	return enc


var _last_log_line := ""


func _on_log(t: String) -> void:
	_last_log_line = t
	if in_combat:
		hud.add_log(t)


# --- Entering and leaving tactical mode -----------------------------------------------------

func _enter_combat(enc: Encounter, opening: Encounter.Opening, initial: Array) -> void:
	encounter = enc
	in_combat = true
	lantern_toggled_this_turn = false
	if environment != null:
		environment.turn_based = true
	for arrow in arrows.duplicate():
		if not arrow.visual_only:
			arrows.erase(arrow)
			arrow.queue_free()
	_swing_t = 0.0
	_recovery_t = 0.0
	context.rascal.movement_locked = false
	selected_action = &""
	hud.clear_log()
	for a in initial:
		a.combatant.aware = true
	# Everyone else who actually perceives Rascal joins from the start; the rest freeze.
	for a in enemies:
		var c := a.combatant
		if enc.combatants.has(c) or c.state != Combatant.State.ACTIVE or a.stun_time > 0.0:
			continue
		if not _lit(rascal_cell()):
			continue
		if (c.aware and LineOfSight.sees(context.terrain, c.cell, rascal_cell(), c.vision_tiles)) \
				or LineOfSight.sees(context.terrain, c.cell, rascal_cell(), c.def.notice_tiles):
			enc.add(c)
	if _carry_active():
		enc.carry_commitment(enc.player(), _carry.actions, _carry.offensive, _carry.move_used)
	_carry = {}
	enc.moved.connect(_on_moved)
	enc.attacked.connect(_on_attacked)
	enc.turn_started.connect(_on_turn_started)
	enc.turn_ended.connect(_on_turn_ended)
	enc.joined.connect(_on_joined)
	enc.round_started.connect(func(_n: int) -> void: hud.rebuild_portraits())
	enc.state_changed.connect(func(_c: Combatant) -> void: hud.rebuild_portraits())
	enc.ended.connect(_on_ended)
	enc.defense_prepared.connect(_on_defense_prepared)
	enc.state_changed.connect(_on_state_changed)
	enc.captured.connect(_on_encounter_captured)
	var r := context.rascal
	r.input_enabled = false
	r.velocity = Vector2.ZERO
	if survival != null:
		survival.set_combat_mode(true)
	context.hud.set_tool_panels_hidden(true)
	if context.hud.hotbar != null:
		context.hud.hotbar.enter_combat(self)
	if structure != null:
		structure.turn_based = true
		structure.collapse_handler = _on_tactical_collapse
	_armed.clear()
	hud.visible = true
	overlay.active = true
	# Number namesakes now so the opening attack line already names the right one.
	var opener: Combatant = initial[0].combatant if not initial.is_empty() else null
	var opener_name := opener.display_name if opener != null else ""
	enc.number_duplicates()
	if opener != null and opener.display_name != opener_name and _last_log_line != "":
		_last_log_line = _last_log_line.replace(opener_name, opener.display_name)
	hud.add_log(_last_log_line)  # the opening attack line, if any
	enc.start(opening)
	# Snap bodies onto the grid (encounter snapped the cells).
	_move_rascal_visual([encounter.player().cell])
	for c in enc.combatants:
		var a := actor_for(c)
		if a:
			a.snap_to_cell()
	hud.rebuild_portraits()
	Events.combat_started.emit(opening)


func _on_ended(outcome: Encounter.Outcome) -> void:
	var enc := encounter
	in_combat = false
	selected_action = &""
	highlighted = null
	var me := enc.player()
	if enc.current() == me and outcome != Encounter.Outcome.DEFEAT:
		_carry = { "time": _now(), "actions": config.actions_per_turn - me.actions_left,
			"offensive": me.offensive_used, "move_used": me.move_used }
	for c in enc.hostiles():
		var a := actor_for(c)
		if a == null:
			continue
		a.highlighted = false
		if c.state == Combatant.State.ACTIVE and outcome != Encounter.Outcome.DEFEAT:
			a.stun_time = config.disengage_stun_seconds
	var r := context.rascal
	r.input_enabled = true
	if survival != null:
		survival.set_combat_mode(false)
	context.hud.set_tool_panels_hidden(false)
	if context.hud.hotbar != null:
		context.hud.hotbar.exit_combat()
	if structure != null:
		structure.turn_based = false
		structure.collapse_handler = Callable()
	if environment != null:
		environment.turn_based = false
	hud.visible = false
	overlay.active = false
	overlay.reachable = {}
	overlay.path = []
	overlay.target_labels = []
	context.camera.target = r
	Events.combat_ended.emit(outcome)
	if outcome == Encounter.Outcome.DEFEAT:
		_knock_out_rascal()


## Rascal is knocked out: nobody may re-engage him while he is dragged back (fixes a second fight,
## and a second return-to-start, starting inside the 2 s window).
func _knock_out_rascal() -> void:
	_knocked_out = true
	_flash_message("Rascal was knocked out. Dragged back to the start...")
	context.rascal.input_enabled = false
	get_tree().create_timer(2.0, false).timeout.connect(_after_defeat)


func _after_defeat() -> void:
	_knocked_out = false
	if survival != null:
		var st: PlayerStats = survival.stats
		# Natural awakening: at least 10% of maximum ordinary HP (Codex knockout table).
		st.health = maxf(st.health, ceilf(st.max_health() * 0.1))
		st.changed.emit()
	if is_inside_tree():
		context.rascal.input_enabled = true
		Events.expedition_exit_requested.emit()


func _on_exit_requested() -> void:
	if in_combat and encounter != null:
		encounter.finish(Encounter.Outcome.ESCAPED)


func end_combat_pressed() -> void:
	if can_end_combat():
		encounter.finish(Encounter.Outcome.ENDED_MANUAL)


func can_end_combat() -> bool:
	return in_combat and encounter != null and encounter.can_end(_sees)


func _sees(h: Combatant, p: Combatant) -> bool:
	if not LineOfSight.sees(context.terrain, h.cell, p.cell, h.vision_tiles):
		return false
	if not _lit(p.cell):
		return false
	# Approved: combined steam/smoke concealment of -10 or worse blocks direct vision.
	return environment == null or not environment.env.blocks_vision(h.cell, p.cell)


## Where the lighting feature makes perception need light (underground), only a lit cell can be
## seen; everywhere else every cell counts as lit. Line of sight still applies on top.
func _lit(cell: Vector2i) -> bool:
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	if lighting == null or not lighting.enemies_need_light():
		return true
	return lighting.is_cell_lit_now(cell)


func _carry_active() -> bool:
	return not _carry.is_empty() and _now() - _carry.time < RESET_GUARD_SECONDS


# --- Turn flow ------------------------------------------------------------------------------

func is_player_turn() -> bool:
	return in_combat and encounter != null and encounter.active and encounter.current() == encounter.player()


## In combat the lantern's shutter can be opened or closed once per turn, on Rascal's turn
## (Stalker, December 16). Why it can't be now ("" when it can). Out of combat: always.
func lantern_toggle_blocked() -> String:
	if not in_combat:
		return ""
	if not is_player_turn():
		return "Wait for your turn"
	if lantern_toggled_this_turn:
		return "The lantern can be opened or closed once per turn"
	return ""


## Call after the lantern was toggled (counts against this turn in combat).
func note_lantern_toggled() -> void:
	if in_combat:
		lantern_toggled_this_turn = true


func is_busy() -> bool:
	return _busy > 0.0


func _on_turn_started(c: Combatant) -> void:
	_fire_buildup_taken.erase(c)
	if c.is_player:
		lantern_toggled_this_turn = false
	hud.rebuild_portraits()
	if c.is_player:
		context.camera.target = context.rascal
		# Arm every pending cave-in: it falls at the end of this turn (one full turn to respond).
		if structure != null:
			for z in structure.system.zones:
				_armed[z] = true


func _on_turn_ended(c: Combatant) -> void:
	selected_action = &""
	# Combat time for fire: each turn is a slice of the 6 s round, so a fire lit mid-round burns
	# until the same point of the next round.
	var fire := _cave_fire()
	if fire != null and encounter != null:
		fire.age_turns(1.0 / float(maxi(1, encounter.order.size())))
	if c.is_player and structure != null:
		for z in structure.system.zones.duplicate():
			if _armed.has(z):
				_armed.erase(z)
				structure.system.collapse(z)
	if encounter.active:
		_check_joins()


func _check_joins() -> void:
	for a in enemies:
		var c := a.combatant
		if encounter.combatants.has(c) or c.state != Combatant.State.ACTIVE or a.stun_time > 0.0:
			continue
		for p in encounter.party():
			if _sees(c, p):
				encounter.join(c)
				a.alert_time = 1.2
				a.snap_to_cell()
				break


func _on_joined(_c: Combatant) -> void:
	hud.rebuild_portraits()


func end_turn_pressed() -> void:
	if is_player_turn() and not is_busy():
		encounter.end_turn()


func _process(delta: float) -> void:
	if not in_combat or encounter == null:
		return
	_busy = maxf(0.0, _busy - delta)
	var cur := encounter.current()
	if encounter.active and cur != null and not cur.is_player and _busy <= 0.0:
		_ai_step(cur)
	_update_overlay()


func _ai_step(c: Combatant) -> void:
	var step := CombatAI.next_step(encounter, c)
	match step.type:
		&"move": encounter.move(c, step.cell)
		&"dash": encounter.dash(c, false)
		&"attack": encounter.attack(c, step.target, step.kind)
		_: encounter.end_turn()
	_busy = maxf(_busy, 0.12 * config.animation_speed_scale)


# --- Player input ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if context == null:
		return
	if not in_combat:
		if event.is_action_pressed(&"primary_action") and sword_selected() and start_swing():
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"interact") and try_overworld_capture():
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"debug_spawn_enemy"):
			var cell := _mouse_cell()
			if _free_for_enemy(cell):
				spawn_enemy(enemy_def(&"runt"), cell)
			get_viewport().set_input_as_handled()
		return
	# Hotbar keys (actions, End Turn) are the hotbar's own (HudHotbar, rebindable).
	if event.is_action_pressed(&"combat_cancel") or event.is_action_pressed(&"secondary_action"):
		cancel_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"primary_action"):
		click_cell(_mouse_cell())
		get_viewport().set_input_as_handled()


func _mouse_cell() -> Vector2i:
	if mouse_cell_override != null:
		return mouse_cell_override
	return Grid.world_to_cell(context.rascal.get_global_mouse_position())


## Selects an action from the action bar. Dash/Double Dash act at once; the others wait for a
## target click. Selecting again cancels.
func select_action(id: StringName) -> void:
	if not is_player_turn() or is_busy():
		return
	if selected_action == id:
		selected_action = &""
		return
	var me := encounter.player()
	if id == Encounter.DASH or id == Encounter.DOUBLE_DASH:
		encounter.dash(me, id == Encounter.DOUBLE_DASH)
		selected_action = &""
		return
	if action_state(id).ok:
		selected_action = id


## Drops the selected action (Esc, right click or the hotbar's Cancel slot).
func cancel_action() -> void:
	selected_action = &""


func action_state(id: StringName) -> Dictionary:
	if encounter == null or not is_player_turn():
		return { "ok": false, "reason": "Not your turn" }
	if id == Encounter.CAPTURE:
		var me := encounter.player()
		var cost := action_cost(id)
		if me.actions_left < cost:
			return { "ok": false, "reason": "Needs %d action%s%s" % [cost, "" if cost == 1 else "s",
					" (rope from the pack + tie)" if rope_retrieval() > 0 else ""] }
		if ropes() <= 0:
			return { "ok": false, "reason": "No rope left" }
		return { "ok": true, "reason": "" }
	return encounter.can_use(encounter.player(), id)


## Actions an action would cost Rascal now (Capture adds taking the rope out of the pack,
## unless a rope is in the Shimmer).
func action_cost(id: StringName) -> int:
	if id == Encounter.CAPTURE:
		return encounter_capture_cost()
	return Encounter.ACTION_COSTS.get(id, 1)


## What an action needs, for the hotbar's cost pips (HotbarCost): the actions it costs now
## (action_cost: Capture includes taking a rope out of the pack) and whether it uses the attack.
func action_requirement(id: StringName) -> Dictionary:
	return HotbarCost.requirement(action_cost(id), Encounter.uses_attack(id))


## What using an item button needs: an item that stands for an action (rope, support) needs that
## action; a potion or food needs item_use_cost() (1, +1 out of the pack); anything else nothing.
func item_requirement(item: ItemDef) -> Dictionary:
	if item == null:
		return HotbarCost.requirement(0, false)
	var action: StringName = HotbarItems.ITEM_ACTIONS.get(item.id, &"")
	if action != &"":
		return action_requirement(action)
	if HotbarItems.has_effect(item):
		return HotbarCost.requirement(item_use_cost(item), false)
	return HotbarCost.requirement(0, false)


## Rascal's action pool this turn, for the hotbar pips (HotbarCost.pool).
func action_pool() -> Dictionary:
	var me: Combatant = encounter.player() if encounter != null else null
	if me == null:
		return HotbarCost.pool(0, config.actions_per_turn if config != null else 2, false, false)
	return HotbarCost.pool(me.actions_left, config.actions_per_turn, me.offensive_used, is_player_turn())


func encounter_capture_cost() -> int:
	return Encounter.ACTION_COSTS[Encounter.CAPTURE] + rope_retrieval()


## Extra actions to get a rope out: 0 when one is in the Shimmer (or bandolier), else the
## configured retrieval cost.
func rope_retrieval() -> int:
	var rope := rope_item()
	return HotbarItems.retrieval_cost(context.inventory, rope, config.restraint_retrieval_actions) if rope != null \
			else config.restraint_retrieval_actions


# --- Item buttons (hotbar) -----------------------------------------------------------------

## Actions using `item` costs in combat: 1 to use it, +1 to take it out of the pack unless it is
## in the Shimmer (or bandolier).
func item_use_cost(item: ItemDef) -> int:
	return 1 + HotbarItems.retrieval_cost(context.inventory, item, config.restraint_retrieval_actions)


## Uses a potion or food from a hotbar item button on Rascal's turn. Returns what happened.
func use_item(item: ItemDef) -> String:
	if not is_player_turn() or is_busy():
		return "busy"
	if not HotbarItems.has_effect(item):
		_flash_message("No combat use")
		return "no use"
	if HotbarItems.total(context.inventory, item) <= 0:
		_flash_message("None left")
		return "none"
	var me := encounter.player()
	var cost := item_use_cost(item)
	var from_pack := not HotbarItems.quick_access(context.inventory, item)
	var survival := get_tree().get_first_node_in_group(&"player_stats")
	var stats: PlayerStats = survival.stats if survival != null else null
	var r := encounter.spend_actions(me, cost, "uses %s%s" % [item.display_name.to_lower(),
			" (from the pack: +1 action)" if from_pack else " (from the Shimmer)"])
	if not r.ok:
		_flash_message(r.reason)
		return r.reason
	var changed := HotbarItems.apply_effects(stats, item)
	HotbarItems.consume_one(context.inventory, item, true)
	if changed != "":
		hud.add_log("%s: %s." % [item.display_name, changed])
	return "used"


## Handles a left click on a cell during Rascal's turn: targeted action if one is selected, else
## movement. Returns a short result string (tests).
func click_cell(cell: Vector2i) -> String:
	if not is_player_turn() or is_busy():
		return "busy"
	var me := encounter.player()
	var who := encounter.grid.occupant_at(cell)
	match selected_action:
		Encounter.QUICK_ATTACK, Encounter.FULL_ATTACK:
			if who == null or not me.is_hostile_to(who):
				var lamp := _lamp_at(cell)
				if lamp != null:
					return _attack_lamp(me, lamp)
				_flash_message("Pick an enemy or a lamp")
				return "no target"
			var r := encounter.attack(me, who, selected_action)
			if not r.ok:
				_flash_message(r.reason)
				return r.reason
			selected_action = &""
			return "attacked"
		Encounter.HALF_PARRY, Encounter.FULL_PARRY:
			var res := encounter.prepare_defense(me, selected_action, who)
			if not res.ok:
				_flash_message(res.reason)
				return res.reason
			selected_action = &""
			return "prepared"
		Encounter.INTERACT:
			return _support_action(cell)
		Encounter.CAPTURE:
			var cr := encounter.capture(me, who, ropes() > 0, rope_retrieval())
			if not cr.ok:
				_flash_message(cr.reason)
				return cr.reason
			selected_action = &""
			return "captured"
	if who != null:
		return "occupied"
	var mv := encounter.move(me, cell)
	if not mv.ok:
		return mv.reason
	if mv.stopped:
		_flash_message(mv.reason)
	return "moved"


## Support action: put up / take down / break a wooden support (1 action). A load-bearing support is
## refused once with the danger symbol (no action spent), then breaks with an instant collapse.
func _support_action(cell: Vector2i) -> String:
	if structure == null:
		return "no structure"
	var me := encounter.player()
	if not encounter.can_use(me, Encounter.INTERACT).ok:
		return "no action"
	var check: int = structure.check_action(cell)
	if check != 0:
		structure._hint_for(check)
		_flash_message("Can't use a support there")
		return "invalid"
	var was_support: bool = structure.system.has_support(cell)
	var unsafe: bool = was_support and structure.system.removal_is_unsafe(cell)
	var result: int = structure.act_on(cell)
	if result != 0:
		return "refused"
	selected_action = &""
	encounter.spend_interact(me, ("breaks a load-bearing support!" if unsafe else "takes down a support") if was_support else "puts up a support")
	return "support"


# --- Capture (Milestone 2) -----------------------------------------------------------------

func rope_item() -> ItemDef:
	return Defs.item(&"rope") if Defs.has_item(&"rope") else null


func ropes() -> int:
	var item := rope_item()
	return context.inventory.count(item) if item != null else 0


## Incapacitated enemy next to Rascal that could be captured outside combat, or null.
func capture_candidate() -> EnemyActor:
	var rc := rascal_cell()
	var best: EnemyActor = null
	var best_d := INF
	for a in enemies:
		var c := a.combatant
		if c.state != Combatant.State.INCAPACITATED or Combatant.gap_cells(rc, 1, c.cell, c.footprint) > 1:
			continue
		var d := a.global_position.distance_to(context.rascal.global_position)
		if d < best_d:
			best_d = d
			best = a
	return best


## E beside an incapacitated enemy outside combat: tie her up (no action economy out of combat).
## Returns true when the key press was used.
func try_overworld_capture() -> bool:
	if in_combat or not context.rascal.input_enabled:
		return false
	var a := capture_candidate()
	if a == null:
		return false
	if ropes() <= 0:
		_flash_message("No rope left to tie her up.")
		return true
	a.combatant.state = Combatant.State.CAPTURED
	a.combatant.stunned_turns = 0
	_register_capture(a.combatant)
	return true


func _on_encounter_captured(_by: Combatant, target: Combatant) -> void:
	_register_capture(target)


## Shared by tactical and overworld capture: uses one rope, records the persistent captive.
func _register_capture(c: Combatant) -> void:
	var item := rope_item()
	if item != null:
		# The free one first in combat (the Shimmer rope is what made it cost less).
		HotbarItems.consume_one(context.inventory, item, in_combat)
	ledger.capture(c)
	var a := actor_for(c)
	var pos := a.global_position if a else Grid.cell_to_world(c.cell)
	if a:
		a.highlighted = false
	overlay.float_text(pos + Vector2(0, -16), "Captured!", Color(0.7, 0.95, 1.0))
	Audio.play(&"support_place", pos)
	Events.enemy_captured.emit(c.id, c.def.id if c.def else &"")


func _on_state_changed(c: Combatant) -> void:
	if c.state == Combatant.State.INCAPACITATED and c.team == Combatant.HOSTILE:
		Events.enemy_incapacitated.emit(_world_of(c))


# --- Cave-ins in tactical mode --------------------------------------------------------------

## Replaces the overworld cave-in handling while in combat: every creature under the falling roof
## rolls Reflex avoidance; everyone is moved to the nearest safe open tile either way (success:
## unhurt; failure: 70 damage minus armor). With nowhere to go, the roof spares that tile.
func _on_tactical_collapse(zone: CaveInSystem.Zone) -> void:
	var cells := {}
	for c in zone.cells:
		cells[c] = true
	var victims: Array[Combatant] = []
	if encounter != null:
		for c in encounter.combatants:
			if c.state != Combatant.State.DEAD and c.cells().any(func(x: Vector2i) -> bool: return cells.has(x)):
				victims.append(c)
	for a in enemies:
		var c := a.combatant
		if not victims.has(c) and c.state != Combatant.State.DEAD and c.cells().any(func(x: Vector2i) -> bool: return cells.has(x)):
			victims.append(c)
	for c in victims:
		encounter.resolve_hazard(c, config.cave_in_hazard_dc, config.cave_in_damage, "cave-in")
		var avoid: Dictionary = structure.system.pending_cells().duplicate()
		for x in cells:
			avoid[x] = true
		for o in encounter.combatants + enemies.map(func(e: EnemyActor) -> Combatant: return e.combatant):
			if o != c and o.state != Combatant.State.DEAD:
				for oc in o.cells():
					avoid[oc] = true
		var safe: Variant = CaveInSystem.find_safe_cell(context.terrain, c.cell, avoid, structure.config.relocation_max_tiles)
		if safe != null:
			c.cell = safe
			if c.is_player:
				_move_rascal_visual([safe])
			elif actor_for(c):
				actor_for(c).snap_to_cell()
		else:
			for oc in c.cells():
				zone.spared.append(oc)
	overlay.float_text(Grid.cell_to_world(zone.cells[0]), "Cave-in!", Color(1, 0.6, 0.3), true)


# --- Presentation ---------------------------------------------------------------------------

func _on_moved(c: Combatant, path: Array[Vector2i]) -> void:
	_fire_buildup(c, path)
	var speed := config.move_anim_tiles_per_second / maxf(config.animation_speed_scale, 0.05)
	if c.is_player:
		_busy = maxf(_busy, _move_rascal_visual(path, speed))
		if environment != null:
			environment.refill_along_path(path)
	else:
		var a := actor_for(c)
		if a:
			_busy = maxf(_busy, a.animate_path(path, speed))
	for step in path:
		Events.footstep.emit(Grid.cell_to_world(step), false)


func _move_rascal_visual(path: Array, speed: float = 1000.0) -> float:
	var r := context.rascal
	if _rascal_tween != null and _rascal_tween.is_valid():
		_rascal_tween.kill()
	_rascal_tween = r.create_tween()
	var dt := 1.0 / speed
	for c in path:
		var p := Grid.cell_to_world(c)
		_rascal_tween.tween_callback(r.face_toward.bind(p, 1.0))
		_rascal_tween.tween_property(r, "global_position", p, dt)
	return dt * path.size()


func _on_attacked(r: Dictionary) -> void:
	_present_attack(r)


func _present_attack(r: Dictionary) -> void:
	var attacker: Combatant = r.attacker
	var target: Combatant = r.target
	var from := _world_of(attacker)
	var to := _world_of(target)
	var scale := config.animation_speed_scale
	var a := actor_for(attacker)
	if r.get("ranged", false):
		# Bow shot: a quick tracer (overshooting on a miss) instead of a lunge.
		if a and not r.get("stray_from", false):
			a.face_toward(to)
			a.lunge(to, 0.6 * scale)
		var end := to if r.hit else to + (to - from).normalized() * Grid.TILE_SIZE * 2.5
		if not r.get("no_tracer", false):
			_busy = maxf(_busy, _arrow_tracer(from, end) + 0.2 * scale)
		Audio.play(&"pickaxe_swing", from)
	elif a:
		_busy = maxf(_busy, a.lunge(to, scale) + 0.25 * scale)
		Events.tool_swung.emit(&"sword", from)
	elif attacker.is_player:
		context.rascal.face_toward(to)
		_swing_visual.flash(to)
		_busy = maxf(_busy, 0.3 * scale)
		Events.tool_swung.emit(&"sword", from)
	var t := actor_for(target)
	if not r.hit:
		overlay.float_text(to, "Miss", Color(0.85, 0.85, 0.85))
		return
	if t:
		t.recoil(from)
	if r.emergency_break:
		overlay.float_text(to, "Shimmerbreak!", Color("c9a6ff"), true)
		Audio.play(&"impact_hard", to)
		return
	var txt := ("CRIT %d" if r.critical else "%d") % r.damage
	overlay.float_text(to, txt, Color(1, 0.35, 0.3) if target.is_player else Color(1, 0.95, 0.6), r.critical)
	Audio.play(&"impact_hard" if r.critical else &"impact_soft", to)
	if r.incapacitated:
		overlay.float_text(to + Vector2(0, -16), "Incapacitated", Color(1, 0.8, 0.4))
	if r.killed:
		overlay.float_text(to + Vector2(0, -16), "Killed", Color(1, 0.4, 0.4))


func _on_defense_prepared(c: Combatant, _kind: StringName, _trigger: Combatant) -> void:
	overlay.float_text(_world_of(c), "Parry ready", Color(0.6, 0.85, 1.0))


func _world_of(c: Combatant) -> Vector2:
	if c.is_player:
		return context.rascal.global_position
	var a := actor_for(c)
	return a.global_position if a else Grid.cell_to_world(c.cell)


func highlight_combatant(c: Combatant) -> void:
	highlighted = c
	for a in enemies:
		a.highlighted = a.combatant == c


func focus_combatant(c: Combatant) -> void:
	var a := actor_for(c)
	context.camera.target = a if a else context.rascal


func hint_text() -> String:
	if _message_t > 0.0:
		return _message
	match selected_action:
		Encounter.QUICK_ATTACK, Encounter.FULL_ATTACK: return "Click an enemy in reach (Esc to cancel)"
		Encounter.HALF_PARRY, Encounter.FULL_PARRY: return "Click Rascal (next attack on him) or an enemy (its next attack)"
		Encounter.INTERACT: return "Click a tile next to Rascal to put up, take down or break a support"
		Encounter.CAPTURE: return "Click an incapacitated enemy next to Rascal to tie her up (%d rope%s)" % [ropes(), "" if ropes() == 1 else "s"]
	if is_player_turn():
		return "Click the ground to move (%d tiles left)" % encounter.player().move_left()
	return ""


func _flash_message(t: String) -> void:
	_message = t
	_message_t = 2.0


func _update_overlay() -> void:
	var me := encounter.player()
	overlay.grid_centre = me.cell
	var cur := encounter.current()
	overlay.active_cells = cur.cells() if cur else []
	overlay.target_labels = []
	overlay.path = []
	overlay.path_contest = {}
	overlay.reachable = {}
	overlay.hover_cell = null
	overlay.collapse_armed = []
	overlay.collapse_pending = []
	if structure != null:
		for z in structure.system.zones:
			if _armed.has(z):
				overlay.collapse_armed.append_array(z.cells)
			else:
				overlay.collapse_pending.append_array(z.cells)
	if not is_player_turn() or is_busy():
		return
	var mc := _mouse_cell()
	overlay.hover_cell = mc
	if selected_action in Encounter.OFFENSIVE:
		for h in encounter.hostiles():
			if h.state == Combatant.State.DEAD or not _is_cell_visible(h.cell):
				continue
			var ok := encounter.can_attack(me, h, selected_action)
			var p := encounter.attack_preview(me, h, selected_action)
			overlay.target_labels.append({ "pos": _world_of(h) + Vector2(0, -30),
				"text": "%d%%" % roundi(p.chance * 100.0) if ok.ok else ok.reason,
				"color": Color(0.6, 1.0, 0.6) if ok.ok else Color(0.8, 0.8, 0.8),
				"plate": ok.ok })
		return
	if selected_action == Encounter.CAPTURE:
		for h in encounter.hostiles():
			if h.state != Combatant.State.INCAPACITATED:
				continue
			var cc := encounter.can_capture(me, h, ropes() > 0, rope_retrieval())
			overlay.target_labels.append({ "pos": _world_of(h) + Vector2(0, -30),
				"text": "Capture" if cc.ok else cc.reason,
				"color": Color(0.6, 0.9, 1.0) if cc.ok else Color(0.8, 0.8, 0.8) })
		return
	if selected_action != &"":
		return
	overlay.reachable = encounter.reachable_cells(me)
	overlay.move_left = me.move_left()
	if mc != me.cell and encounter.grid.occupant_at(mc) == null:
		var pv := encounter.preview_move(me, mc)
		overlay.path = pv.path if pv.ok else [mc]
		overlay.path_ok = pv.ok
		overlay.path_cost = pv.cost
		overlay.path_contest = pv.get("contest", {})


func _is_cell_visible(cell: Vector2i) -> bool:
	var v := get_tree().get_first_node_in_group(&"visibility") if is_inside_tree() else null
	return v == null or v.is_cell_visible(cell)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Placeholder sword arc drawn over Rascal during a swing or tactical strike.
class SwordSwing:
	extends Node2D
	## Placeholder blade length (Stalker, 2026-12-11: twice the first version).
	const BLADE_PX := 44.0
	var feature: CombatFeature
	var _flash_t := 0.0
	var _flash_dir := Vector2.RIGHT

	func _init() -> void:
		z_index = 5

	func flash(toward: Vector2) -> void:
		_flash_t = 0.25
		_flash_dir = (toward - feature.context.rascal.global_position).normalized()

	func _process(delta: float) -> void:
		_flash_t = maxf(0.0, _flash_t - delta)
		queue_redraw()

	func _draw() -> void:
		if feature == null or feature.context == null:
			return
		var r := feature.context.rascal
		var t := 0.0
		var dir := r.aim_direction
		if feature.swinging():
			var sword := feature.context.tools.find(&"sword")
			var total: float = sword.def.swing_interval if sword else 0.225
			t = 1.0 - feature._swing_t / total
		elif _flash_t > 0.0:
			t = 1.0 - _flash_t / 0.25
			dir = _flash_dir
		else:
			return
		var base := dir.angle()
		var ang := base - 1.2 + 2.4 * t
		var p := r.global_position
		draw_line(p, p + Vector2.from_angle(ang) * BLADE_PX, Color(0.9, 0.92, 1.0), 3.0)
		draw_arc(p, BLADE_PX - 4.0, base - 1.2, ang, 16, Color(1, 1, 1, 0.35), 2.0)


# --- Lamps and fire (lighting feature) ------------------------------------------------------

func _cave_fire() -> CaveFire:
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	return lighting.fire if lighting != null and "fire" in lighting else null


func _lamp_at(cell: Vector2i) -> CaveLight:
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	return lighting.lamp_at(cell) if lighting != null and lighting.has_method(&"lamp_at") else null


## Attack action aimed at a lamp in combat: costs the attack like any other.
func _attack_lamp(me: Combatant, lamp: CaveLight) -> String:
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	var r := encounter.strike_object(me, lamp.cell, selected_action, "the lamp", lighting.config.lamp_defense)
	if not r.ok:
		_flash_message(r.reason)
		return r.reason
	selected_action = &""
	context.rascal.face_toward(lamp.global_position)
	_present_lamp_hit(lamp, r)
	return "attacked lamp"


## A lamp broke (the lighting feature has already set the 3x3 block alight): everyone standing in
## that block takes the lamp's fire damage. In combat through the encounter; out of combat through
## a throwaway encounter, like a stray arrow, so the same pools and log are used.
func lamp_burst(lamp: CaveLight, area: Array) -> void:
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	var dmg: int = lighting.config.lamp_burst_damage if lighting != null else 50
	var cells := {}
	for c: Vector2i in area:
		cells[c] = true
	var enc := encounter if in_combat and encounter != null else null
	if enc == null:
		if _knocked_out:
			return
		enc = _new_encounter()
	var me := enc.player()
	var victims: Array[Combatant] = []
	if cells.has(me.cell):
		victims.append(me)
	for a in enemies:
		var c := a.combatant
		if not (c.state == Combatant.State.ACTIVE or c.state == Combatant.State.INCAPACITATED):
			continue
		for oc in c.cells():
			if cells.has(oc):
				victims.append(c)
				break
	for v in victims:
		var dealt := enc.environment_damage(v, dmg, "burning lamp oil")
		var pos := context.rascal.global_position if v == me else actor_for(v).global_position
		overlay.float_text(pos, "%d" % dealt, Color(1.0, 0.55, 0.2))
		if v != me:
			var a := actor_for(v)
			a.alert_time = maxf(a.alert_time, 1.2)
			v.aware = true
			if v.state == Combatant.State.INCAPACITATED:
				Events.enemy_incapacitated.emit(a.global_position)
	if enc != encounter and me.state == Combatant.State.KNOCKED_OUT:
		_knock_out_rascal()


## Moving through fire in combat: `fire_buildup` (50) Burning buildup, once per turn per creature.
## Out of combat there is no buildup (statuses only exist in combat in Mystaria).
func _fire_buildup(c: Combatant, path: Array[Vector2i]) -> void:
	var fire := _cave_fire()
	if fire == null or not in_combat or encounter == null or _fire_buildup_taken.has(c) or fire.tiles.is_empty():
		return
	for step in path:
		var hit := false
		for dy in c.footprint:
			for dx in c.footprint:
				if fire.is_burning(step + Vector2i(dx, dy)):
					hit = true
		if hit:
			_fire_buildup_taken[c] = true
			encounter.apply_status(c, &"burning", fire.config.fire_buildup)
			return
