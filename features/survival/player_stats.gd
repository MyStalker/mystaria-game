class_name PlayerStats
extends RefCounted
## Rascal's survival state: health, mana, food, water and the separate sprint reserve.
## Pure simulation (no nodes); the survival feature drives it and the HUD draws it.
##
## Rules (GAME_VISION.md Stage 2 + Assignment 001 section 5):
## - No stamina. Walking costs nothing.
## - Work costs food and water at 1:2. Whatever food or water is missing is paid in mana
##   (reserve energy). If mana can't cover it either, the work is refused and nothing is spent.
## - The sprint reserve (~20% of max mana) is spent whenever Rascal sprints and refills for free
##   whenever he isn't sprinting. When it is empty, sprinting draws ordinary mana (provisional).
## - Home sleep: mana full, health to at least 50%, sprint reserve full, no free food or water.
## - Maximum health and mana come from the hero sheet when one is linked (HeroSheet.max_hp() and
##   max_mp(): Codex natural HP and MP plus training), so leveling up and spending points raise
##   them. Without a hero (stand-alone tests) the config's max_health / max_mana are used.
##   Raising a maximum never refills the current value (no HP/MP refill on level).

signal changed
## A work request was refused for lack of food, water and mana. Emitted once per exhaustion
## episode (reset when work succeeds again or stats are restored).
signal work_exhausted

const EPSILON := 0.0001

var config: SurvivalConfig
## The hero sheet the maxima come from (null: use the config). Set with link_hero().
var hero: HeroSheet
## Multiplier on sprint cost from outside survival (encumbrance: burdened sprinting costs more).
var sprint_cost_scale := 1.0

var health: float
var mana: float
var food: float
var water: float
var sprint_reserve: float
## Hero Shimmer reserve (Codex 22 Nov 22): equal to max ordinary HP. Tactical combat damage
## (core/combat/PlayerStatsPool) spends it after health; qualifying sleep restores it fully.
## `shimmer_state` uses ResourcePool.Shimmer (0 none, 1 dormant, 2 active, 3 broken).
var shimmer: float
var shimmer_state: int = 1
## Rascal's statuses (frost and later hunger, thirst...). His combat Combatant shares this set, so
## the HUD health bar and the selected-character panel read it directly.
var statuses := StatusSet.new()

var _exhaustion_announced := false


func _init(p_config: SurvivalConfig, p_hero: HeroSheet = null) -> void:
	config = p_config
	hero = p_hero
	health = max_health()
	mana = max_mana()
	food = config.max_food
	water = config.max_water
	sprint_reserve = max_sprint_reserve()
	shimmer = max_shimmer()


## Maximum ordinary health: the hero sheet's natural HP, or the config without a hero.
func max_health() -> float:
	return float(hero.max_hp()) if hero != null else config.max_health


## Maximum mana: the hero sheet's MP (floor(END) + 10 + Mana Capacity training), or the config.
func max_mana() -> float:
	return float(hero.max_mp()) if hero != null else config.max_mana


## Takes the maxima from `p_hero` from now on. Current values above a lower maximum are cut down to
## it; nothing is refilled.
func link_hero(p_hero: HeroSheet) -> void:
	hero = p_hero
	health = minf(health, max_health())
	mana = minf(mana, max_mana())
	shimmer = minf(shimmer, max_shimmer())
	sprint_reserve = minf(sprint_reserve, max_sprint_reserve())
	changed.emit()


func max_shimmer() -> float:
	return max_health()


func max_sprint_reserve() -> float:
	return max_mana() * config.sprint_reserve_fraction


# --- Work -----------------------------------------------------------------------------------

## What `units` of work would cost right now: {food, water, mana, affordable}.
func work_cost(units: float) -> Dictionary:
	var food_need := maxf(units, 0.0) * config.food_per_work_unit
	var water_need := maxf(units, 0.0) * config.water_per_work_unit
	var food_use := minf(food, food_need)
	var water_use := minf(water, water_need)
	var mana_use := (food_need - food_use) * config.mana_per_missing_food \
		+ (water_need - water_use) * config.mana_per_missing_water
	return {
		"food": food_use, "water": water_use, "mana": mana_use,
		"affordable": mana_use <= mana + EPSILON,
	}


## True if `units` of work could be paid for now (food/water, falling back to mana).
func can_work(units: float = 1.0) -> bool:
	return work_cost(units).affordable


## Pays for `units` of work. Returns false and spends nothing if it can't be afforded.
## The excavation feature calls this before each strike.
func try_spend_work(units: float = 1.0) -> bool:
	var cost := work_cost(units)
	if not cost.affordable:
		if not _exhaustion_announced:
			_exhaustion_announced = true
			work_exhausted.emit()
		return false
	_exhaustion_announced = false
	food = _snap(food - cost.food)
	water = _snap(water - cost.water)
	mana = _snap(mana - cost.mana)
	changed.emit()
	return true


## True when work is currently being paid from mana because food or water has run out.
func is_using_mana_reserve() -> bool:
	return food <= EPSILON or water <= EPSILON


# --- Sprint ---------------------------------------------------------------------------------

## True if sprinting is possible right now.
func can_sprint() -> bool:
	if sprint_reserve > EPSILON:
		return true
	return config.sprint_uses_mana_when_reserve_empty and mana > EPSILON


## Spends sprint energy for `tiles` sprinted: reserve first, then (provisionally) mana.
## Returns how much was actually paid.
func spend_sprint(tiles: float) -> float:
	var need := maxf(tiles, 0.0) * config.sprint_cost_per_tile * sprint_cost_scale
	var from_reserve := minf(sprint_reserve, need)
	sprint_reserve = _snap(sprint_reserve - from_reserve)
	var from_mana := 0.0
	if config.sprint_uses_mana_when_reserve_empty:
		from_mana = minf(mana, need - from_reserve)
		mana = _snap(mana - from_mana)
	if from_reserve + from_mana > 0.0:
		changed.emit()
	return from_reserve + from_mana


## Refills the reserve for `seconds` spent not sprinting (standing or moving). Costs nothing.
func regen_sprint(seconds: float) -> void:
	var before := sprint_reserve
	sprint_reserve = minf(max_sprint_reserve(), sprint_reserve + maxf(seconds, 0.0) * config.sprint_regen_per_second)
	if sprint_reserve != before:
		changed.emit()


# --- Health ---------------------------------------------------------------------------------

## Reduces health (cave-ins, future combat). Clamped at 0; what happens at 0 is not designed yet.
func apply_damage(amount: float, source: StringName = &"unknown") -> void:
	if amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	changed.emit()
	Events.player_damaged.emit(amount, source)


func heal(amount: float) -> void:
	health = minf(max_health(), health + maxf(amount, 0.0))
	changed.emit()


# --- Recovery -------------------------------------------------------------------------------

## Baseline home sleep: mana full, health raised to at least 50% (never lowered), sprint reserve
## full. Food and water are not restored.
func home_rest() -> void:
	mana = max_mana()
	health = maxf(health, max_health() * config.home_min_health_fraction)
	sprint_reserve = max_sprint_reserve()
	shimmer = max_shimmer()
	shimmer_state = 1
	_exhaustion_announced = false
	changed.emit()


## What home_rest() would leave, without changing anything (the bed panel's preview):
## { "health", "mana", "sprint", "shimmer" } after sleeping. Kept beside home_rest() so the two
## read the same rule; tests check they agree.
func home_rest_preview() -> Dictionary:
	return {
		"health": maxf(health, max_health() * config.home_min_health_fraction),
		"mana": max_mana(),
		"sprint": max_sprint_reserve(),
		"shimmer": max_shimmer(),
	}


## Debug: refill one stat (&"health", &"mana", &"food", &"water", &"sprint") or &"all".
func debug_restore(stat: StringName) -> void:
	match stat:
		&"health": health = max_health()
		&"mana": mana = max_mana()
		&"food": food = config.max_food
		&"water": water = config.max_water
		&"sprint": sprint_reserve = max_sprint_reserve()
		&"all":
			health = max_health()
			mana = max_mana()
			food = config.max_food
			water = config.max_water
			sprint_reserve = max_sprint_reserve()
			shimmer = max_shimmer()
			shimmer_state = 1
		_:
			push_warning("PlayerStats.debug_restore: unknown stat %s" % stat)
			return
	_exhaustion_announced = false
	changed.emit()


## Debug/tests: set one stat directly (clamped to its range).
func debug_set(stat: StringName, value: float) -> void:
	match stat:
		&"health": health = clampf(value, 0.0, max_health())
		&"mana": mana = clampf(value, 0.0, max_mana())
		&"food": food = clampf(value, 0.0, config.max_food)
		&"water": water = clampf(value, 0.0, config.max_water)
		&"sprint": sprint_reserve = clampf(value, 0.0, max_sprint_reserve())
		_:
			push_warning("PlayerStats.debug_set: unknown stat %s" % stat)
			return
	changed.emit()


## Current and maximum of a stat, for the HUD.
func get_value(stat: StringName) -> float:
	match stat:
		&"health": return health
		&"mana": return mana
		&"food": return food
		&"water": return water
		&"sprint": return sprint_reserve
	return 0.0


func get_max(stat: StringName) -> float:
	match stat:
		&"health": return max_health()
		&"mana": return max_mana()
		&"food": return config.max_food
		&"water": return config.max_water
		&"sprint": return max_sprint_reserve()
	return 0.0


static func _snap(v: float) -> float:
	return 0.0 if v < EPSILON else v
