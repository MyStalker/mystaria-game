class_name Encounter
extends RefCounted
## Tactical combat state and resolution. Pure simulation: no nodes, input or drawing. The combat
## feature turns clicks into these calls; CombatAI uses the same public calls, so enemies obey the
## same rules. Every outcome is announced with a signal and a log line for presentation.
##
## Turn: two actions, at most one offensive attack (Quick 1 action at -2, Full 2 actions). Ordinary
## movement is a splittable free allowance; Dash (1 action) doubles it, Double Dash (2 actions)
## doubles it again. Opening context and the overworld opening attack are tracked (see
## resolve_opening / start).

enum Opening { PARTY_AMBUSH, NORMAL, ENEMY_AMBUSH }
enum Outcome { NONE, VICTORY_AVAILABLE, ENDED_MANUAL, ESCAPED, DEFEAT }

## Action kinds (also used for previews and the action bar).
const QUICK_ATTACK := &"quick_attack"
const FULL_ATTACK := &"full_attack"
const DASH := &"dash"
const DOUBLE_DASH := &"double_dash"
const HALF_PARRY := &"half_parry"
const FULL_PARRY := &"full_parry"
const INTERACT := &"interact"
## Capture an incapacitated foe with a restraint (Milestone 2). Its listed cost is the use only;
## taking the restraint out of the ordinary pack costs one more action (see capture_cost()).
const CAPTURE := &"capture"

const ACTION_COSTS := {
	QUICK_ATTACK: 1, FULL_ATTACK: 2, DASH: 1, DOUBLE_DASH: 2, HALF_PARRY: 1, FULL_PARRY: 2, INTERACT: 1, CAPTURE: 1,
}
const OFFENSIVE := [QUICK_ATTACK, FULL_ATTACK]


## Whether an action of `kind` uses the turn's one attack (the hotbar's sunburst pip). Using the
## attack never costs an action of its own: Full Attack is 2 actions plus the attack.
static func uses_attack(kind: StringName) -> bool:
	return kind in OFFENSIVE

signal log_line(text: String)
signal round_started(round_number: int)
signal turn_started(c: Combatant)
signal turn_ended(c: Combatant)
signal moved(c: Combatant, path: Array[Vector2i])
## result: see _resolve_attack().
signal attacked(result: Dictionary)
signal damaged(c: Combatant, amount: int, critical: bool, info: Dictionary)
signal state_changed(c: Combatant)
signal budget_changed(c: Combatant)
signal defense_prepared(c: Combatant, kind: StringName, trigger: Combatant)
signal joined(c: Combatant)
signal ended(outcome: Outcome)
## `by` restrained the incapacitated `target` (Milestone 2).
signal captured(by: Combatant, target: Combatant)
## A status was added, escalated, broken or expired on `c` (presentation refreshes bars and icons).
signal status_changed(c: Combatant, id: StringName)

var config: CombatConfig
var dice: CombatDice
var grid: TacticalGrid
var progression: Progression
## Layered battlefield (liquids, ice, steam/smoke, hazards). Optional: null = bare terrain.
## Set with set_environment() so the grid sees difficult water and ice too.
var environment: TacticalEnvironment
var combatants: Array[Combatant] = []
var order: Array[Combatant] = []
var turn_index := -1
var round_number := 0
var active := false
var opening: Opening = Opening.NORMAL
## True while the opening ambush round is running (only the ambushing side acts).
var ambush_round := false
var outcome: Outcome = Outcome.NONE
## id -> {actions, offensive} commitment already spent by an opening attack, applied on that
## combatant's first turn.
var _pending_commitment: Dictionary = {}
## ids whose opening attack has been resolved (an opening is resolved exactly once).
var _openings_resolved: Dictionary = {}


func _init(p_terrain: TerrainMap, p_config: CombatConfig, p_dice: CombatDice) -> void:
	config = p_config
	dice = p_dice
	grid = TacticalGrid.new(p_terrain)
	grid.difficult_terrain = config.difficult_terrain
	grid.occupants = combatants


## Attaches the shared environment: deep water and ice become difficult terrain, steam and smoke
## penalise attacks along their sightline (and -10 blocks direct vision), and environment time
## advances one round at the start of every round after the first.
func set_environment(env: TacticalEnvironment) -> void:
	environment = env
	grid.environment = env


func add(c: Combatant) -> void:
	if combatants.has(c):
		return
	combatants.append(c)


func find(id: StringName) -> Combatant:
	for c in combatants:
		if c.id == id:
			return c
	return null


func current() -> Combatant:
	if turn_index < 0 or turn_index >= order.size():
		return null
	return order[turn_index]


func party() -> Array[Combatant]:
	return combatants.filter(func(c: Combatant) -> bool: return c.team == Combatant.PARTY)


func hostiles() -> Array[Combatant]:
	return combatants.filter(func(c: Combatant) -> bool: return c.team == Combatant.HOSTILE)


func player() -> Combatant:
	for c in combatants:
		if c.is_player:
			return c
	return null


# --- Opening and initiative -----------------------------------------------------------------

## Resolves an overworld opening attack exactly once, before tactical combat exists. The original
## weapon and target are used; the attack spends the opener's first-turn offensive commitment.
## Returns the attack result (result.hit decides whether combat starts at all).
## `force_hit`: the overworld strike physically connected, so it always hits (Stalker, 2026-12-11);
## the d20 is still rolled for a natural 20 critical threat.
func resolve_opening(attacker: Combatant, target: Combatant, force_hit: bool = false) -> Dictionary:
	if _openings_resolved.has(attacker.id):
		return {}
	_openings_resolved[attacker.id] = true
	var kind := FULL_ATTACK if config.opening_attack_full else QUICK_ATTACK
	var target_was_aware := target.aware
	var r := _resolve_attack(attacker, target, kind, false, true, force_hit)
	r.opening = true
	r.target_was_aware = target_was_aware
	_pending_commitment[attacker.id] = { "actions": ACTION_COSTS[kind], "offensive": true }
	target.aware = true
	return r


## Applies budget already spent in the overworld moments ago (no free reset of attack or movement
## by ending and restarting combat). Used on `c`'s first turn.
func carry_commitment(c: Combatant, actions: int, offensive: bool, move_used: int) -> void:
	var pc: Dictionary = _pending_commitment.get(c.id, { "actions": 0, "offensive": false })
	pc.actions = mini(config.actions_per_turn, pc.actions + actions)
	pc.offensive = pc.offensive or offensive
	pc.move_used = move_used
	_pending_commitment[c.id] = pc


## Starts combat. `p_opening`: PARTY_AMBUSH gives the party an ambush turn before initiative,
## ENEMY_AMBUSH gives the hostiles one; NORMAL rolls initiative straight away.
func start(p_opening: Opening = Opening.NORMAL) -> void:
	opening = p_opening
	active = true
	number_duplicates()
	for c in combatants:
		_snap(c)
		c.aware = true
	_line("Combat begins (%s)." % ["party ambush", "normal initiative", "enemy ambush"][opening])
	for c in combatants:
		c.initiative = _roll_initiative(c)
	if opening != Opening.NORMAL:
		var side := Combatant.PARTY if opening == Opening.PARTY_AMBUSH else Combatant.HOSTILE
		ambush_round = true
		order = _sorted(combatants.filter(func(c: Combatant) -> bool: return c.team == side and c.can_act()))
		round_number = 0
		_line("Ambush turn.")
	else:
		_new_round()
		return
	turn_index = -1
	_advance()


func _roll_initiative(c: Combatant) -> int:
	var n := dice.d20()
	var total := n + c.agility
	_line("%s initiative: d20 %d + Agility %d = %d" % [c.display_name, n, c.agility, total])
	return total


## Highest initiative first; ties: higher Agility, then the party, then a seeded coin.
func _sorted(list: Array) -> Array[Combatant]:
	var out: Array[Combatant] = []
	out.assign(list)
	var tie := {}
	for c in out:
		tie[c] = dice.randf()
	out.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		if a.initiative != b.initiative: return a.initiative > b.initiative
		if a.agility != b.agility: return a.agility > b.agility
		if a.team != b.team: return a.team == Combatant.PARTY
		return tie[a] > tie[b])
	return out


func _new_round() -> void:
	ambush_round = false
	round_number += 1
	if environment != null and round_number > 1:
		environment.advance_round()
	_expire_statuses()
	order = _sorted(combatants.filter(func(c: Combatant) -> bool: return c.can_act()))
	turn_index = -1
	round_started.emit(round_number)
	_line("Round %d." % round_number)
	_advance()


## Adds a combatant that perceived the fight. It rolls initiative and acts from the next round
## (or later this round if its initiative slot is still ahead of the current turn).
func join(c: Combatant) -> void:
	if combatants.has(c):
		return
	combatants.append(c)
	c.aware = true
	_snap(c)
	number_duplicates()
	c.initiative = _roll_initiative(c)
	if not ambush_round:
		var cur := current()
		var i := 0
		while i < order.size() and (order[i].initiative > c.initiative or (order[i].initiative == c.initiative and order[i].agility >= c.agility)):
			i += 1
		if i <= turn_index:
			pass  # its slot has passed: it waits for the next round
		else:
			order.insert(i, c)
		turn_index = order.find(cur)
	_line("%s joins the fight." % c.display_name)
	joined.emit(c)


func _snap(c: Combatant) -> void:
	var fit: Variant = grid.nearest_fit(c.cell, c.footprint, c)
	if fit != null:
		c.cell = fit


# --- Turns ----------------------------------------------------------------------------------

func _advance() -> void:
	while true:
		turn_index += 1
		if turn_index >= order.size():
			if not active:
				return
			_new_round()
			return
		var c := order[turn_index]
		if not c.can_act():
			continue
		_begin_turn(c)
		if c.stunned_turns > 0:
			c.stunned_turns -= 1
			_line("%s is stunned and loses the turn." % c.display_name)
			turn_ended.emit(c)
			continue
		if c.is_frozen_solid():
			_line("%s is frozen solid and loses the turn." % c.display_name)
			turn_ended.emit(c)
			continue
		return


func _begin_turn(c: Combatant) -> void:
	c.actions_left = config.actions_per_turn
	c.offensive_used = false
	c.move_used = 0
	c.dash_level = 0
	c.moves_this_turn = 0
	if not c.prepared.is_empty():
		_line("%s's prepared %s expires." % [c.display_name, _pretty(c.prepared.kind)])
		c.prepared = {}
	if _pending_commitment.has(c.id):
		var pc: Dictionary = _pending_commitment[c.id]
		_pending_commitment.erase(c.id)
		c.actions_left -= pc.actions
		c.offensive_used = pc.offensive
		c.move_used = pc.get("move_used", 0)
		if pc.offensive:
			_line("%s already attacked this turn (%d action spent)." % [c.display_name, pc.actions])
		elif pc.actions > 0 or c.move_used > 0:
			_line("%s carries over spent actions/movement from moments ago." % c.display_name)
	turn_started.emit(c)
	budget_changed.emit(c)


func end_turn() -> void:
	var c := current()
	if c == null or not active:
		return
	turn_ended.emit(c)
	if not active:
		return
	_advance()


# --- Movement -------------------------------------------------------------------------------

## Preview of moving `c` to `goal`: {ok, path, cost, reason}. Spends nothing.
func preview_move(c: Combatant, goal: Vector2i) -> Dictionary:
	if c != current():
		return { "ok": false, "path": [], "cost": 0, "reason": "Not this combatant's turn" }
	var r := grid.reachable(c.cell, c.footprint, c.move_left(), c)
	var path := TacticalGrid.path_to(r, c.cell, goal)
	if path.is_empty():
		return { "ok": false, "path": [], "cost": 0, "reason": "Out of movement range" if grid.fits(goal, c.footprint, c) else "Blocked" }
	return { "ok": true, "path": path, "cost": r.cost[goal], "reason": "", "contest": contest_on_path(c, path) }


## The zone-of-control contest a path would trigger, if any: {controller, chance, step_index}
## (chance = probability of getting away), or {} when the path leaves no hostile zone.
func contest_on_path(c: Combatant, path: Array) -> Dictionary:
	if not config.zone_of_control:
		return {}
	var at := c.cell
	for i in path.size():
		var step: Vector2i = path[i]
		var ignore_first: bool = c.dash_level >= 2 and c.move_used == 0 and i == 0
		var controller := _controller_left(c, at, step)
		if controller != null and not ignore_first:
			return { "controller": controller, "chance": escape_chance(c, controller), "step_index": i }
		at = step
	return {}


## Mover's bonus for slipping out of a zone of control: Agility + 2 per Dash this turn (Stalker,
## 2026-12-11: Dash +2, Double Dash +4, and Double Dash's first tile is free).
func escape_bonus(c: Combatant) -> int:
	return c.agility + 2 * c.dash_level


## Target the mover must reach to slip away: 10 + the controller's Attack, mirroring a hit check.
func escape_target(controller: Combatant) -> int:
	return 10 + controller.attack_bonus


## Probability that `mover` gets away from `controller`: one d20 + escape bonus >= 10 + Attack
## (natural 1 fails, natural 20 succeeds), shown like a hit chance; each +2 is +10 points.
func escape_chance(mover: Combatant, controller: Combatant) -> float:
	return CombatRules.hit_chance(escape_bonus(mover), escape_target(controller))


func reachable_cells(c: Combatant) -> Dictionary:
	return grid.reachable(c.cell, c.footprint, c.move_left(), c).cost


## Moves along the previewed path. Hostile movement control may stop it at a zone boundary.
## Returns {ok, path (actually walked), stopped, reason}.
func move(c: Combatant, goal: Vector2i) -> Dictionary:
	var p := preview_move(c, goal)
	if not p.ok:
		return { "ok": false, "path": [], "stopped": false, "reason": p.reason }
	var walked: Array[Vector2i] = []
	var at := c.cell
	var spent := 0
	var contested := false
	var stopped := false
	for i in p.path.size():
		var step: Vector2i = p.path[i]
		if config.zone_of_control and not contested:
			var ignore_first: bool = c.dash_level >= 2 and c.move_used == 0 and spent == 0 and i == 0
			var controller := _controller_left(c, at, step)
			if controller != null and not ignore_first:
				contested = true
				if not _movement_contest(c, controller):
					stopped = true
					break
		spent += grid.enter_cost(step, c.footprint)
		at = step
		walked.append(step)
	c.cell = at
	c.move_used += spent
	c.moves_this_turn += 1
	if not walked.is_empty():
		moved.emit(c, walked)
	budget_changed.emit(c)
	return { "ok": true, "path": walked, "stopped": stopped, "reason": "Stopped at the enemy's guard" if stopped else "" }


## Strongest hostile whose 1-tile control zone the step crosses out of (Codex 22 Nov 16), or null.
func _controller_left(mover: Combatant, from: Vector2i, to: Vector2i) -> Combatant:
	var best: Combatant = null
	for h in combatants:
		if not h.is_hostile_to(mover) or h.state != Combatant.State.ACTIVE or h.stunned_turns > 0 or h.is_frozen_solid():
			continue
		var before := Combatant.gap_cells(from, mover.footprint, h.cell, h.footprint)
		var after := Combatant.gap_cells(to, mover.footprint, h.cell, h.footprint)
		if before == 1 and after > 1:
			if best == null or h.attack_bonus > best.attack_bonus:
				best = h
	return best


## Disengage check (base procedure provisional: Technique retired, not migrated; dash bonus approved
## by Stalker 2026-12-11): d20 + Agility + 2 per Dash >= 10 + controller Attack. One check per move
## against the strongest controller.
func _movement_contest(mover: Combatant, controller: Combatant) -> bool:
	var a := dice.d20()
	var bonus := escape_bonus(mover)
	var target := escape_target(controller)
	var ok := CombatRules.attack_hits(a, bonus, target)
	_line("%s disengages from %s: d20 %d %s%s = %d vs %d: %s" % [mover.display_name, controller.display_name,
		a, _signed(bonus), " (Dash +%d)" % (2 * mover.dash_level) if mover.dash_level > 0 else "", a + bonus, target,
		"gets away" if ok else "held at the boundary"])
	return ok


# --- Actions --------------------------------------------------------------------------------

## Whether `c` could spend an action of `kind` now (ignores targets). {ok, reason}.
func can_use(c: Combatant, kind: StringName) -> Dictionary:
	if c != current() or not active:
		return { "ok": false, "reason": "Not this combatant's turn" }
	var cost: int = ACTION_COSTS.get(kind, 1)
	if c.actions_left < cost:
		return { "ok": false, "reason": "Needs %d action%s" % [cost, "" if cost == 1 else "s"] }
	if kind in OFFENSIVE and c.offensive_used:
		return { "ok": false, "reason": "Already attacked this turn" }
	if kind == DASH and c.dash_level >= 2:
		return { "ok": false, "reason": "Already double dashed" }
	if kind == DOUBLE_DASH and c.dash_level > 0:
		return { "ok": false, "reason": "Already dashed" }
	if kind in [HALF_PARRY, FULL_PARRY]:
		if c.state != Combatant.State.ACTIVE:
			return { "ok": false, "reason": "Cannot parry while incapacitated" }
		if c.reach <= 0:
			return { "ok": false, "reason": "Needs a ready melee weapon" }
	return { "ok": true, "reason": "" }


func dash(c: Combatant, double: bool = false) -> Dictionary:
	var kind := DOUBLE_DASH if double else DASH
	var ok := can_use(c, kind)
	if not ok.ok:
		return ok
	c.actions_left -= ACTION_COSTS[kind]
	c.dash_level = 2 if double else c.dash_level + 1
	_line("%s %s (movement %d tiles)." % [c.display_name, "double dashes" if double else "dashes", c.move_allowance()])
	budget_changed.emit(c)
	return ok


## Spends one action on an interaction resolved by the caller (e.g. breaking a support).
func spend_interact(c: Combatant, what: String) -> Dictionary:
	var ok := can_use(c, INTERACT)
	if not ok.ok:
		return ok
	c.actions_left -= 1
	_line("%s: %s." % [c.display_name, what])
	budget_changed.emit(c)
	return ok


## Spends `n` actions on something resolved by the caller (using an item). {ok, reason}.
func spend_actions(c: Combatant, n: int, what: String) -> Dictionary:
	if c != current() or not active:
		return { "ok": false, "reason": "Not this combatant's turn" }
	if c.actions_left < n:
		return { "ok": false, "reason": "Needs %d action%s" % [n, "" if n == 1 else "s"] }
	c.actions_left -= n
	_line("%s %s." % [c.display_name, what])
	budget_changed.emit(c)
	return { "ok": true, "reason": "" }


## Prepares Half/Full Parry with a trigger: the defender itself (next attack on it) or a hostile
## (next attack by that hostile). Parry only protects its user. {ok, reason}.
func prepare_defense(c: Combatant, kind: StringName, trigger: Combatant) -> Dictionary:
	var ok := can_use(c, kind)
	if not ok.ok:
		return ok
	if trigger == null:
		return { "ok": false, "reason": "Choose who triggers it" }
	if trigger.team == c.team and trigger != c:
		return { "ok": false, "reason": "Parry only protects its user" }
	c.actions_left -= ACTION_COSTS[kind]
	var bonus := config.full_parry_bonus if kind == FULL_PARRY else config.half_parry_bonus
	c.prepared = { "kind": kind, "bonus": bonus, "trigger": trigger.id }
	_line("%s prepares %s (+%d defense) %s." % [c.display_name, _pretty(kind), bonus,
		"against the next attack on them" if trigger == c else "against %s's next attack" % trigger.display_name])
	defense_prepared.emit(c, kind, trigger)
	budget_changed.emit(c)
	return ok


## Whether `attacker` can attack `target` with `kind` now. {ok, reason}.
func can_attack(attacker: Combatant, target: Combatant, kind: StringName) -> Dictionary:
	var ok := can_use(attacker, kind)
	if not ok.ok:
		return ok
	if target == null or not attacker.is_hostile_to(target):
		return { "ok": false, "reason": "Not a hostile target" }
	if target.state in [Combatant.State.DEAD, Combatant.State.KNOCKED_OUT, Combatant.State.CAPTURED]:
		return { "ok": false, "reason": "Target is already down" }
	if attacker.gap_to(target) > attacker.attack_range():
		return { "ok": false, "reason": "Out of reach" if attacker.ranged_range <= 0 else "Out of range" }
	if not _attack_line_clear(attacker, target):
		return { "ok": false, "reason": "No clear line" }
	if environment != null and concealment_between(attacker, target) >= environment.config.vision_block_threshold:
		return { "ok": false, "reason": "Can't see through the steam and smoke" }
	return ok


## Hit chance and numbers for targeting previews. Spends nothing.
func attack_preview(attacker: Combatant, target: Combatant, kind: StringName) -> Dictionary:
	var bonus := _attack_bonus(attacker, kind) - concealment_between(attacker, target)
	var def := _defense(target, attacker)
	return { "chance": CombatRules.hit_chance(bonus, def.target), "bonus": bonus, "target": def.target }


func attack(attacker: Combatant, target: Combatant, kind: StringName) -> Dictionary:
	var ok := can_attack(attacker, target, kind)
	if not ok.ok:
		return { "ok": false, "reason": ok.reason }
	attacker.actions_left -= ACTION_COSTS[kind]
	attacker.offensive_used = true
	var r := _resolve_attack(attacker, target, kind)
	budget_changed.emit(attacker)
	return r


func _attack_bonus(attacker: Combatant, kind: StringName) -> int:
	var b := attacker.attack_bonus
	if kind == QUICK_ATTACK:
		b += CombatRules.QUICK_ATTACK_PENALTY
	if attacker.state == Combatant.State.INCAPACITATED:
		b += config.incapacitated_attack_penalty
	return b


## Steam/smoke Attack penalty between two combatants (points, >= 0): the clearest footprint pair.
func concealment_between(a: Combatant, t: Combatant) -> int:
	if environment == null:
		return 0
	var best := 1 << 20
	for ac in a.cells():
		for tc in t.cells():
			best = mini(best, environment.concealment(ac, tc))
	return best


## {target, pressure, parry_bonus, parry_owner}
func _defense(target: Combatant, attacker: Combatant) -> Dictionary:
	var pp := pressure_on(target)
	var bonus := 0
	var parry := false
	if not target.prepared.is_empty() and target.state == Combatant.State.ACTIVE \
			and (target.prepared.trigger == target.id or target.prepared.trigger == attacker.id):
		bonus = target.prepared.bonus
		parry = true
	var helpless := 0
	if target.state == Combatant.State.INCAPACITATED:
		helpless = config.incapacitated_defense_penalty
	return { "target": CombatRules.defense_target(target.agility, pp, bonus + helpless), "pressure": pp,
		"parry_bonus": bonus, "parry": parry, "helpless": helpless }


## PROVISIONAL: net Pressure = conscious, able hostiles adjacent to `target` beyond the first, plus
## Pressure Points from the target's own statuses (Freeze: 2, Codex 22 Nov 22), cap 3.
func pressure_on(target: Combatant) -> int:
	var n := 0
	for h in combatants:
		if h.is_hostile_to(target) and h.state == Combatant.State.ACTIVE and h.stunned_turns == 0 \
				and not h.is_frozen_solid() and h.gap_to(target) <= 1:
			n += 1
	return clampi(maxi(0, n - 1) + target.status_pressure(), 0, CombatRules.PRESSURE_CAP)


func _attack_line_clear(a: Combatant, t: Combatant) -> bool:
	# Any footprint cell pair with a clear line will do (only matters for 2x2 bodies and corners).
	for ac in a.cells():
		for tc in t.cells():
			if LineOfSight.clear(grid.terrain, ac, tc):
				return true
	return false


## Rolls one attack and applies it. Returns:
## {ok, attacker, target, kind, natural, bonus, defense, pressure, parry_bonus, hit, threat,
##  confirm_natural, critical, raw, armor, ap, damage, absorbed, emergency_break, killed,
##  incapacitated}
func _resolve_attack(attacker: Combatant, target: Combatant, kind: StringName, stray: bool = false, allow_stray: bool = true, force_hit: bool = false) -> Dictionary:
	var veil := concealment_between(attacker, target)
	var bonus := _attack_bonus(attacker, kind) - veil
	var def := _defense(target, attacker)
	if def.parry:
		_line("%s's %s triggers." % [target.display_name, _pretty(target.prepared.kind)])
		target.prepared = {}
	var natural := dice.d20()
	var hit := force_hit or CombatRules.attack_hits(natural, bonus, def.target)
	var r := {
		"ok": true, "attacker": attacker, "target": target, "kind": kind, "natural": natural,
		"bonus": bonus, "defense": def.target, "pressure": def.pressure, "parry_bonus": def.parry_bonus,
		"hit": hit, "threat": natural == 20, "confirm_natural": 0, "critical": false,
		"raw": attacker.raw_hit, "armor": target.armor, "ap": attacker.ap, "damage": 0,
		"emergency_break": false, "killed": false, "incapacitated": false, "opening": false,
		"concealment": veil, "ranged": is_shot(attacker, target), "stray_from": stray, "stray": {},
		"shatter": false, "status_buildup": 0,
	}
	var head := ("%s's stray arrow → %s" % [attacker.display_name, target.display_name]) if stray \
		else ("%s %s → %s" % [attacker.display_name, _pretty(kind), target.display_name])
	var text := "%s: d20 %d %s = %d vs %d" % [head, natural, _signed(bonus), natural + bonus, def.target]
	if veil > 0:
		text += " (steam/smoke −%d)" % veil
	if def.pressure > 0:
		text += " (Pressure %d)" % def.pressure
	if def.parry_bonus > 0:
		text += " (Parry +%d)" % def.parry_bonus
	if def.helpless < 0:
		text += " (incapacitated target −%d)" % -def.helpless
	if natural == 1:
		text += ", natural 1"
	if force_hit:
		text += " (overworld strike: always hits)"
	if not hit:
		_line(text + ": miss.")
		attacked.emit(r)
		if is_shot(attacker, target) and config.stray_arrows and allow_stray and not stray:
			r.stray = _stray_arrow(attacker, target, kind)
		return r
	if natural == 20:
		# Confirmation reuses the snapshotted bonus and defense target (Codex 22 Nov 23).
		var cn := dice.d20()
		r.confirm_natural = cn
		r.critical = CombatRules.confirms(cn, bonus, def.target)
		text += ", natural 20, confirm d20 %d %s = %d: %s" % [cn, _signed(bonus), cn + bonus, "CRITICAL" if r.critical else "not confirmed"]
	var raw := attacker.raw_hit
	# Shatter (Codex 13, Nov 19): a physical attack that would injure a Frozen (advanced Freeze)
	# target doubles its incoming Attack Power before defenses and removes the Freeze. Every attack in
	# this slice is physical. The shattering blow adds no new frost (PROVISIONAL: ordering is open).
	var shatter := target.is_frozen_solid() and CombatRules.mitigate(raw, attacker.ap, target.armor) > 0
	r.shatter = shatter
	if shatter:
		raw *= 2
		r.raw = raw
	var dmg := CombatRules.mitigate(raw, attacker.ap, target.armor, r.critical)
	if attacker.state == Combatant.State.INCAPACITATED:
		dmg = floori(dmg * config.incapacitated_damage_factor)
	r.damage = dmg
	text += ": hit, %d raw%s − max(0, AR %d − AP %d) = %d%s" % [raw, " (Shatter ×2)" if shatter else "", target.armor, attacker.ap,
		CombatRules.mitigate(raw, attacker.ap, target.armor), " ×2 = %d" % dmg if r.critical else ""]
	if attacker.state == Combatant.State.INCAPACITATED:
		text += " (halved, incapacitated)"
	_line(text + " damage.")
	if shatter:
		_break_status(target, StatusCatalog.FREEZE, "%s's ice shatters!" % target.display_name)
	_apply_damage(target, dmg, r)
	if not shatter and attacker.hit_status != &"" and attacker.hit_status_ratio > 0.0:
		r.status_buildup = status_buildup_for(attacker, r.critical)
		apply_status(target, attacker.hit_status, r.status_buildup)
	attacked.emit(r)
	return r


## Applies post-mitigation damage through the target's pool and updates its state.
func _apply_damage(target: Combatant, dmg: int, info: Dictionary) -> void:
	var was := target.state
	if was == Combatant.State.INCAPACITATED and dmg > 0 and not info.get("over_time", false):
		# Direct damage can kill an incapacitated target; damage over time cannot.
		target.state = Combatant.State.DEAD
		info.killed = true
		_line("%s is killed." % target.display_name)
		damaged.emit(target, dmg, info.get("critical", false), info)
		state_changed.emit(target)
		_award(target)
		_check_end()
		return
	var res := target.pool.take_damage(dmg)
	info.emergency_break = res.emergency_break
	if res.emergency_break:
		_line("%s's Shimmer Guard shatters, negating the blow!" % target.display_name)
	if res.shimmer_activated:
		_line("%s's Shimmer reserve awakens." % target.display_name)
	damaged.emit(target, dmg if not res.emergency_break else 0, info.get("critical", false), info)
	if target.pool.total() <= 0 and was == Combatant.State.ACTIVE:
		if target.is_player:
			target.state = Combatant.State.KNOCKED_OUT
			_line("%s is knocked out." % target.display_name)
		else:
			target.state = Combatant.State.INCAPACITATED
			target.stunned_turns = 1
			target.prepared = {}
			info.incapacitated = true
			_line("%s is incapacitated." % target.display_name)
			_award(target)
		state_changed.emit(target)
		_check_end()


func _award(target: Combatant) -> void:
	if progression == null or target.team != Combatant.HOSTILE or target.xp <= 0:
		return
	var got := progression.award_defeat(target.id, target.xp)
	if got > 0:
		_line("+%d XP (%s)." % [got, target.display_name])


## Attack on an object standing on `cell` (a lamp): the attack roll against the object's fixed
## `defense`, damage = raw hit minus 0 armor (objects wear none; criticals are not rolled against
## objects). In combat it uses the attacker's turn like any attack (`spend`); the overworld strike
## passes spend = false. Returns {ok, reason, hit, natural, bonus, defense, damage}.
func strike_object(attacker: Combatant, cell: Vector2i, kind: StringName, what: String, defense: int,
		force_hit: bool = false, spend: bool = true) -> Dictionary:
	if spend:
		var ok := can_use(attacker, kind)
		if not ok.ok:
			return { "ok": false, "reason": ok.reason }
	if Combatant.gap_cells(attacker.cell, attacker.footprint, cell, 1) > attacker.attack_range():
		return { "ok": false, "reason": "Out of reach" if attacker.ranged_range <= 0 else "Out of range" }
	var clear := false
	for ac in attacker.cells():
		if LineOfSight.clear(grid.terrain, ac, cell):
			clear = true
			break
	if not clear:
		return { "ok": false, "reason": "No clear line" }
	if spend:
		attacker.actions_left -= ACTION_COSTS[kind]
		attacker.offensive_used = true
	var bonus := _attack_bonus(attacker, kind)
	var natural := dice.d20()
	var hit := force_hit or CombatRules.attack_hits(natural, bonus, defense)
	var dmg := CombatRules.mitigate(attacker.raw_hit, attacker.ap, 0) if hit else 0
	_line("%s %s → %s: d20 %d %s = %d vs %d: %s" % [attacker.display_name, _pretty(kind), what, natural, _signed(bonus),
		natural + bonus, defense, ("hit, %d damage." % dmg) if hit else "miss."])
	if spend:
		budget_changed.emit(attacker)
	return { "ok": true, "reason": "", "hit": hit, "natural": natural, "bonus": bonus, "defense": defense, "damage": dmg }


## Damage from the environment (a lamp bursting into flame): straight to the pool, no roll, armor
## does not reduce it (PROVISIONAL: fire is not a physical blow). Returns the damage dealt.
func environment_damage(c: Combatant, amount: int, what: String) -> int:
	if amount <= 0 or not (c.state == Combatant.State.ACTIVE or c.state == Combatant.State.INCAPACITATED):
		return 0
	_line("%s is caught in the %s: %d damage." % [c.display_name, what, amount])
	_apply_damage(c, amount, { "critical": false, "hazard": true })
	return amount


## Environmental hazard (cave-in): Reflex avoidance d20 + Agility - 2 x Pressure vs `dc`; failure
## takes `damage` minus armor. Returns {avoided, natural, damage}.
func resolve_hazard(c: Combatant, dc: int, damage: int, what: String) -> Dictionary:
	var n := dice.d20()
	var reflex := c.agility - CombatRules.PRESSURE_STEP * pressure_on(c)
	var avoided := c.state == Combatant.State.ACTIVE and CombatRules.attack_hits(n, reflex, dc)
	var out := { "avoided": avoided, "natural": n, "damage": 0 }
	if avoided:
		_line("%s dodges the %s: Reflex d20 %d %s = %d vs DC %d." % [c.display_name, what, n, _signed(reflex), n + reflex, dc])
		return out
	var dmg := maxi(0, damage - c.armor)
	out.damage = dmg
	_line("%s is caught by the %s: Reflex d20 %d %s = %d vs DC %d, %d − AR %d = %d damage." % [c.display_name, what, n,
		_signed(reflex), n + reflex, dc, damage, c.armor, dmg])
	_apply_damage(c, dmg, { "critical": false, "hazard": true })
	return out


# --- Ranged attacks and stray arrows (Milestone 2) ------------------------------------------

## True when `attacker` reaches `target` with its bow rather than a melee weapon.
func is_shot(attacker: Combatant, _target: Combatant) -> bool:
	return attacker.ranged_range > 0


## Cells a missed arrow flies through after passing the target: along the shooter -> target line,
## up to the shooter's range, stopping at the first cell that blocks vision.
func stray_cells(attacker: Combatant, target: Combatant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a := attacker.centre()
	var b := target.centre()
	var dir := (b - a)
	if dir.length() < 0.001:
		return out
	dir = dir.normalized()
	var start := a.distance_to(b)
	var d := start
	var seen := {}
	for oc in target.cells():
		seen[oc] = true
	for oc in attacker.cells():
		seen[oc] = true
	while d <= attacker.ranged_range + 0.5:
		d += 0.25
		var p := a + dir * d
		var c := Vector2i(floori(p.x), floori(p.y))
		if seen.has(c):
			continue
		seen[c] = true
		if grid.terrain.blocks_vision(c) or not grid.terrain.in_bounds(c):
			break
		out.append(c)
	return out


## PROVISIONAL (TACTICAL_COMBAT_DESIGN: "missed arrows can strike another creature"; no procedure
## in canon): the arrow flies on past the target; the first creature in its path, friend or foe,
## receives a fresh attack roll with the same bonus. A stray arrow never strays again.
func _stray_arrow(attacker: Combatant, target: Combatant, kind: StringName) -> Dictionary:
	for c in stray_cells(attacker, target):
		var who := grid.occupant_at(c)
		if who == null or who == attacker or who == target or who.state in [Combatant.State.DEAD, Combatant.State.CAPTURED]:
			continue
		_line("The arrow flies on toward %s." % who.display_name)
		return _resolve_attack(attacker, who, kind, true)
	return {}


## A free-standing attack outside the turn structure (overworld arrows): no budget is spent and
## no stray roll happens (the overworld arrow is a real projectile). Returns the attack result.
func resolve_free_attack(attacker: Combatant, target: Combatant, kind: StringName = QUICK_ATTACK, force_hit: bool = false) -> Dictionary:
	return _resolve_attack(attacker, target, kind, false, false, force_hit)


# --- Capture (Milestone 2) ------------------------------------------------------------------

## Actions a capture costs: the restraint's use (1) plus one to take it out of the ordinary pack
## (`retrieval_actions`: 1 from the pack, 0 from Shimmer or an eligible bandolier).
func capture_cost(retrieval_actions: int) -> int:
	return ACTION_COSTS[CAPTURE] + maxi(0, retrieval_actions)


## Whether `by` can capture `target` now: its turn, an incapacitated foe within reach, a restraint
## to hand and enough actions. {ok, reason, cost}.
func can_capture(by: Combatant, target: Combatant, has_restraint: bool, retrieval_actions: int) -> Dictionary:
	var cost := capture_cost(retrieval_actions)
	if by != current() or not active:
		return { "ok": false, "reason": "Not this combatant's turn", "cost": cost }
	if by.state != Combatant.State.ACTIVE:
		return { "ok": false, "reason": "Cannot capture while incapacitated", "cost": cost }
	if target == null or not by.is_hostile_to(target):
		return { "ok": false, "reason": "Pick an incapacitated enemy", "cost": cost }
	if target.state != Combatant.State.INCAPACITATED:
		return { "ok": false, "reason": "Only incapacitated enemies can be captured", "cost": cost }
	if by.gap_to(target) > 1:
		return { "ok": false, "reason": "Stand next to her first", "cost": cost }
	if not has_restraint:
		return { "ok": false, "reason": "No rope left", "cost": cost }
	if by.actions_left < cost:
		return { "ok": false, "reason": "Needs %d actions" % cost, "cost": cost }
	return { "ok": true, "reason": "", "cost": cost }


## Restrains `target`. The caller removes the restraint from the inventory. No XP: the individual
## already awarded its XP when it was incapacitated (once per individual). {ok, reason, cost}.
func capture(by: Combatant, target: Combatant, has_restraint: bool, retrieval_actions: int) -> Dictionary:
	var ok := can_capture(by, target, has_restraint, retrieval_actions)
	if not ok.ok:
		return ok
	by.actions_left -= ok.cost
	target.state = Combatant.State.CAPTURED
	target.stunned_turns = 0
	target.prepared = {}
	var spent := "%d action%s" % [ok.cost, "" if ok.cost == 1 else "s"]
	if retrieval_actions > 0:
		spent += ": rope from the pack + tie"
	_line("%s ties up %s (%s)." % [by.display_name, target.display_name, spent])
	_award(target)  # no-op unless she somehow was never awarded (deduplicated per individual)
	state_changed.emit(target)
	captured.emit(by, target)
	budget_changed.emit(by)
	return ok


# --- Statuses (Codex unified status engine, 35_Magical_Media_and_Contests.md Nov 22) ---------

## Effective status HP: current ordinary HP; Heroes (Rascal) are floored at 25% of max HP. Shimmer
## HP is not part of the threshold. Minimum 1.
func status_hp(c: Combatant) -> int:
	var h := c.pool.get_hp()
	if c.is_player:
		h = maxi(h, ceili(config.hero_status_hp_floor * c.pool.get_max_hp() - 0.000001))
	return maxi(1, h)


## Buildup one landed hit delivers: raw hit (without Rascal's trained Damage) x the attack's ratio (ice sword and test runts 1.0:
## equal to the damage), x2 on a confirmed critical (Codex 35: a critical doubles damage AND
## buildup), halved for an incapacitated attacker (TACTICAL_COMBAT_DESIGN: half damage and status
## buildup). Armor does not reduce buildup (Codex 35 prototype baseline).
func status_buildup_for(attacker: Combatant, critical: bool) -> int:
	var basis := attacker.buildup_hit if attacker.buildup_hit >= 0 else attacker.raw_hit
	var b := float(basis) * attacker.hit_status_ratio
	if critical:
		b *= 2.0
	if attacker.state == Combatant.State.INCAPACITATED:
		b *= config.incapacitated_damage_factor
	return floori(b + 0.000001)


## Adds `amount` buildup of `id` to `c` and checks severity when the application lands: standard at
## 1x effective status HP, advanced at 2x. Severity only escalates on a new application (falling HP
## never promotes it by itself). Refreshes the three-round window. Returns the new severity.
func apply_status(c: Combatant, id: StringName, amount: int) -> int:
	# Before start() counts too: the overworld opening strike lands before the fight begins.
	if outcome != Outcome.NONE or amount <= 0 or not (c.state == Combatant.State.ACTIVE or c.state == Combatant.State.INCAPACITATED):
		return c.statuses.severity(id)
	var h := status_hp(c)
	var total := c.statuses.buildup(id) + amount
	var before := c.statuses.severity(id)
	var sev := StatusSet.Severity.NONE
	if total >= 2 * h:
		sev = StatusSet.Severity.ADVANCED
	elif total >= h:
		sev = StatusSet.Severity.STANDARD
	sev = maxi(sev, before)
	c.statuses.put(id, total, sev, maxi(1, round_number), h, 2 * h)
	var name := StatusCatalog.display_name(id)
	var text := "%s gains %d %s buildup (%d; standard %d, advanced %d)" % [c.display_name, amount, name.to_lower(), total, h, 2 * h]
	if sev > before:
		if sev == StatusSet.Severity.ADVANCED:
			text += ": frozen solid!" if id == StatusCatalog.FREEZE else ": %s (advanced)!" % name
			c.prepared = {}
		else:
			text += ": %s (standard), movement halved, 2 Pressure Points." % name if id == StatusCatalog.FREEZE else ": %s (standard)." % name
	else:
		text += "."
	_line(text)
	status_changed.emit(c, id)
	return sev


func _break_status(c: Combatant, id: StringName, text: String) -> void:
	if not c.statuses.has(id):
		return
	c.statuses.remove(id)
	_line(text)
	status_changed.emit(c, id)


## Start of each round: statuses with no new contact for `status_window_rounds` rounds expire.
func _expire_statuses() -> void:
	for c in combatants:
		for e in c.statuses.entries():
			var id: StringName = e.id
			var at: int = c.statuses.raw(id).get("applied_round", round_number)
			if StatusCatalog.is_combat(id) and round_number - at >= config.status_window_rounds:
				_break_status(c, id, "%s's %s fades." % [c.display_name, String(e.name).to_lower()] if id != StatusCatalog.FREEZE \
					else "%s thaws: the frost melts away." % c.display_name)


## Stalker, 2026-12-14: every status ends when combat ends (however it ends).
func _clear_combat_statuses() -> void:
	for c in combatants:
		var gone := c.statuses.clear_combat()
		for id in gone:
			status_changed.emit(c, id)


# --- Ending ---------------------------------------------------------------------------------

func all_hostiles_down() -> bool:
	for h in hostiles():
		if h.state == Combatant.State.ACTIVE:
			return false
	return true


## Manual End Combat is allowed when every hostile is incapacitated/dead, or none of the able
## hostiles can see any party member (`sees` is a Callable(hostile, party_member) -> bool).
func can_end(sees: Callable) -> bool:
	if not active:
		return false
	if all_hostiles_down():
		return true
	for h in hostiles():
		if h.state != Combatant.State.ACTIVE:
			continue
		for p in party():
			if p.state != Combatant.State.KNOCKED_OUT and sees.call(h, p):
				return false
	return true


func finish(p_outcome: Outcome) -> void:
	if not active:
		return
	active = false
	outcome = p_outcome
	_line(["", "Victory.", "Combat ended.", "Escaped.", "Defeated."][p_outcome])
	_clear_combat_statuses()
	ended.emit(p_outcome)
	_restore_names()


# --- Combat numbering -----------------------------------------------------------------------

## Stalker, 2026-12-12: when several combatants share a name they are numbered for this fight
## ("Kobold runt 1", "Kobold runt 2") so the log, portraits and targeting can tell them apart.
## Numbers are handed out in the order combatants entered the fight; a combatant keeps its number
## for the whole fight, and a newcomer takes the lowest free number (numbering a lone namesake
## already in the fight as 1). Returns true if any name changed.
func number_duplicates() -> bool:
	var groups := {}
	for c in combatants:
		if c.is_player:
			continue
		if c.name_number == 0:
			c.base_name = c.display_name
		if not groups.has(c.base_name):
			groups[c.base_name] = []
		groups[c.base_name].append(c)
	var changed := false
	for n: String in groups:
		var list: Array = groups[n]
		if list.size() < 2:
			continue
		var used := {}
		for c: Combatant in list:
			if c.name_number > 0:
				used[c.name_number] = true
		var k := 1
		for c: Combatant in list:
			if c.name_number > 0:
				continue
			while used.has(k):
				k += 1
			used[k] = true
			c.name_number = k
			c.display_name = "%s %d" % [n, k]
			changed = true
	return changed


## Combat numbers last one fight: names go back once it ends.
func _restore_names() -> void:
	for c in combatants:
		if c.name_number > 0:
			c.display_name = c.base_name
			c.name_number = 0


func _check_end() -> void:
	var p := player()
	if p != null and p.state == Combatant.State.KNOCKED_OUT:
		finish(Outcome.DEFEAT)


# --- Helpers --------------------------------------------------------------------------------

func _line(t: String) -> void:
	log_line.emit(t)


static func _signed(v: int) -> String:
	return ("+ %d" % v) if v >= 0 else ("− %d" % -v)


static func _pretty(kind: StringName) -> String:
	return String(kind).replace("_", " ").capitalize()
