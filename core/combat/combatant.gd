class_name Combatant
extends RefCounted
## One participant's tactical state. Pure data plus small queries; rules live in Encounter and
## CombatRules. Built from an EnemyDef (fixed profile) or from Rascal's HeroSheet + PlayerStats.

## CAPTURED: restrained with a rope (Milestone 2); out of the fight, still a persistent entity.
enum State { ACTIVE, INCAPACITATED, DEAD, KNOCKED_OUT, CAPTURED }

const PARTY := &"party"
const HOSTILE := &"hostile"

## Unique individual id (XP is awarded once per id).
var id: StringName
var display_name := ""
var team: StringName = HOSTILE
var is_player := false
var def: EnemyDef
var pool: ResourcePool

var cell := Vector2i.ZERO
var footprint := 1
var raw_hit := 0
## Raw hit that status buildup scales from (-1: raw_hit). Rascal's trained Damage is left out of it.
var buildup_hit := -1
var ap := 0
var armor := 0
var attack_bonus := 0
var agility := 0
var move_tiles := 6
var reach := 1
## Bow range in tiles (0 = melee only). Hunters shoot up to this far with a clear line.
var ranged_range := 0
var ai_profile: StringName = &"swarm"
var xp := 0
var vision_tiles := 7.0
var boss := false

var state: State = State.ACTIVE
## Unaware creatures can be ambushed.
var aware := false
var initiative := 0
## Turns to skip (incapacitated creatures are stunned on their first turn).
var stunned_turns := 0
## Active statuses (frost buildup...). Rascal shares PlayerStats.statuses; enemies own theirs.
var statuses := StatusSet.new()
## On-hit status of the ordinary attack (weapon or enemy profile): id and buildup as a fraction of
## the hit's raw damage (1.0 = buildup equal to the damage). &"" = none.
var hit_status: StringName = &""
var hit_status_ratio := 0.0

# Per-turn budget.
var actions_left := 0
var offensive_used := false
var move_used := 0
## 0 none, 1 Dash (x2 allowance), 2 Double Dash (x4).
var dash_level := 0
var moves_this_turn := 0
## Prepared defense: {kind, bonus, trigger: StringName} or empty.
var prepared: Dictionary = {}
## Name before combat numbering ("Kobold runt"), and this fight's number (0 = not numbered).
## Encounter.number_duplicates() sets both; Encounter.finish() puts display_name back.
var base_name := ""
var name_number := 0


static func from_enemy(p_def: EnemyDef, p_id: StringName) -> Combatant:
	var c := Combatant.new()
	c.id = p_id
	c.def = p_def
	c.display_name = p_def.display_name
	c.team = HOSTILE
	c.pool = ResourcePool.new(p_def.max_hp, p_def.max_mp, p_def.has_shimmer)
	c.footprint = p_def.footprint
	c.raw_hit = p_def.raw_hit
	c.ap = p_def.ap
	c.armor = p_def.armor
	c.attack_bonus = p_def.attack_bonus
	c.agility = p_def.agility
	c.move_tiles = p_def.move_tiles
	c.reach = p_def.reach_tiles
	c.ranged_range = p_def.ranged_range_tiles
	c.ai_profile = p_def.ai_profile
	c.xp = p_def.xp
	c.vision_tiles = p_def.perception_tiles
	c.boss = p_def.boss
	c.hit_status = p_def.hit_status
	c.hit_status_ratio = p_def.hit_status_ratio
	return c


static func from_hero(sheet: HeroSheet, p_pool: ResourcePool, base_move: int = 6) -> Combatant:
	var c := Combatant.new()
	c.id = &"rascal"
	c.display_name = "Rascal"
	c.team = PARTY
	c.is_player = true
	c.aware = true
	c.pool = p_pool
	c.raw_hit = sheet.raw_hit()
	c.buildup_hit = sheet.untrained_raw_hit()
	c.ap = sheet.weapon_ap()
	c.armor = sheet.armor_rating()
	c.attack_bonus = sheet.attack_bonus()
	c.agility = sheet.agility()
	c.move_tiles = base_move
	c.reach = sheet.reach_tiles()
	if sheet.weapon != null:
		c.hit_status = sheet.weapon.hit_status
		c.hit_status_ratio = sheet.weapon.hit_status_ratio
	if p_pool is PlayerStatsPool:
		c.statuses = (p_pool as PlayerStatsPool).stats.statuses
	return c


func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in footprint:
		for x in footprint:
			out.append(cell + Vector2i(x, y))
	return out


func occupies(c: Vector2i) -> bool:
	return c.x >= cell.x and c.y >= cell.y and c.x < cell.x + footprint and c.y < cell.y + footprint


## Longest distance (tile gap) at which this combatant's ordinary attack reaches.
func attack_range() -> int:
	return maxi(reach, ranged_range)


func is_down() -> bool:
	return state != State.ACTIVE


## Can still take turns (incapacitated creatures act after their stunned turn; canon).
func can_act() -> bool:
	return state == State.ACTIVE or state == State.INCAPACITATED


func is_hostile_to(other: Combatant) -> bool:
	return team != other.team


func move_allowance() -> int:
	var tiles := move_tiles * (1 << dash_level)
	match statuses.severity(StatusCatalog.FREEZE):
		StatusSet.Severity.STANDARD:
			# Standard Freeze halves movement speed (Codex 22, Nov 22). Rounded down (rounding open).
			tiles = tiles / 2
		StatusSet.Severity.ADVANCED:
			tiles = 0
	return tiles


## Advanced Freeze: encased in ice, completely incapacitated until the ice breaks or melts.
func is_frozen_solid() -> bool:
	return statuses.severity(StatusCatalog.FREEZE) == StatusSet.Severity.ADVANCED


## Pressure Points this combatant's own statuses grant against it (standard or advanced Freeze: 2).
func status_pressure() -> int:
	return 2 if statuses.severity(StatusCatalog.FREEZE) != StatusSet.Severity.NONE else 0


func move_left() -> int:
	return maxi(0, move_allowance() - move_used)


## Chebyshev gap between two footprints (0 = overlapping, 1 = adjacent).
func gap_to(other: Combatant) -> int:
	return gap_cells(cell, footprint, other.cell, other.footprint)


static func gap_cells(a: Vector2i, fa: int, b: Vector2i, fb: int) -> int:
	var dx := maxi(0, maxi(a.x - (b.x + fb - 1), b.x - (a.x + fa - 1)))
	var dy := maxi(0, maxi(a.y - (b.y + fb - 1), b.y - (a.y + fa - 1)))
	return maxi(dx, dy)


## Centre of the footprint in cell units (for distances).
func centre() -> Vector2:
	return Vector2(cell) + Vector2(footprint, footprint) * 0.5
