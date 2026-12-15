class_name HeroSheet
extends RefCounted
## Rascal's combat sheet: attributes, level, XP ledger and combat equipment. Derived numbers come
## from CombatRules, so they follow the current additive Codex formulas. HP and MP *values* live in
## survival's PlayerStats; this sheet only says what the maxima should be.
##
## The approved illustrative STR build (TACTICAL_COMBAT_DESIGN.md, Dec 11) is available as
## `benchmark(level)`; it is a test reference, not a forced allocation.

const EQUIPMENT_DIR := "res://data/combat/equipment/"
## Stalker, 2026-12-14: for status-effect testing Rascal fights with an ice sword (frost buildup
## equal to its damage). Level 1 gets the ice sword (the starting sword's numbers); later levels get
## an icy copy of their graded sword. Set false to return to the plain benchmark loadout.
const TEST_ICE_SWORD := true

## Survives map changes like PlayerStats.persistent_stats. reset_persistent() for a new character.
static var persistent: HeroSheet

var level := 1
var str_attr := 13.0
var end_attr := 9.0
var dex_attr := 5.0
var int_attr := 5.0
var skl_attr := 5.0
## Codex MP from the benchmark table (no general MP formula is applied in Milestone 1).
var codex_mp := 19
var weapon: CombatEquipmentDef
var armor: CombatEquipmentDef
var progression := Progression.new()


static func get_persistent() -> HeroSheet:
	if persistent == null:
		persistent = benchmark(1)
	return persistent


static func reset_persistent() -> void:
	persistent = null


static func equipment(id: StringName) -> CombatEquipmentDef:
	return load(EQUIPMENT_DIR + String(id) + ".tres")


## Approved STR benchmark: innate 5s, +8 STR / +4 END at L1, +1 STR / +1 END per level, +1 all at L5.
## Loadout: starting, C, B, A, S for levels 1-5.
static func benchmark(p_level: int) -> HeroSheet:
	var h := HeroSheet.new()
	h.level = p_level
	var milestone := p_level / 5
	h.str_attr = 13 + (p_level - 1) + milestone
	h.end_attr = 9 + (p_level - 1) + milestone
	h.dex_attr = 5 + milestone
	h.int_attr = 5 + milestone
	h.skl_attr = 5 + milestone
	h.codex_mp = [19, 20, 21, 22, 24][clampi(p_level - 1, 0, 4)]
	var grade: String = ["", "c", "b", "a", "s"][clampi(p_level - 1, 0, 4)]
	if grade == "":
		h.weapon = equipment(&"starter_sword")
		h.armor = equipment(&"starter_armor")
	else:
		h.weapon = equipment(StringName("boughsteel_sword_" + grade))
		h.armor = equipment(StringName("medium_armor_" + grade))
	if TEST_ICE_SWORD:
		h.weapon = icy(h.weapon) if grade != "" else equipment(&"ice_sword")
	h.progression.xp = CombatRules.xp_for_level(p_level)
	return h


## A copy of `weapon` that deals frost buildup equal to its damage.
static func icy(weapon: CombatEquipmentDef) -> CombatEquipmentDef:
	var w: CombatEquipmentDef = weapon.duplicate()
	w.display_name = "Ice " + weapon.display_name.to_lower()
	w.hit_status = StatusCatalog.FREEZE
	w.hit_status_ratio = 1.0
	return w


func max_hp() -> int:
	return CombatRules.natural_hp(end_attr)


func weapon_rating() -> int:
	return weapon.rating() if weapon else 0


func armor_rating() -> int:
	return armor.rating() if armor else 0


func weapon_ap() -> int:
	return weapon.ap if weapon else 0


func raw_hit() -> int:
	return CombatRules.raw_damage_str(str_attr, weapon_rating())


func attack_bonus() -> int:
	return CombatRules.attack_attribute_bonus(str_attr, dex_attr)


func agility() -> int:
	return CombatRules.agility_attribute_bonus(end_attr, dex_attr)


func reach_tiles() -> int:
	return weapon.reach_tiles if weapon else 1
