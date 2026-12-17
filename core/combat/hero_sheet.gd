class_name HeroSheet
extends RefCounted
## Rascal's combat sheet: attributes, level, XP ledger, progression budgets and combat equipment.
## Derived numbers come from CombatRules, so they follow the current additive Codex formulas. HP and
## MP *values* live in survival's PlayerStats; this sheet says what the maxima are (PlayerStats reads
## max_hp() and max_mp() from here).
##
## Progression (PROGRESSION_RECOVERY_DESIGN.md "Author approval: starting attributes and
## progression interface"; Codex public training guide):
## - innate STR/END/DEX/INT/SKL 5 each, no racial multiplier (Kobold, 1.0 in this game's scale);
## - allocatable attribute points earned = 2 x level + 10 starting bonus points (12 at level 1);
## - TP earned = floor(2 x level + 0.5 x allocated SKL) through level 10 (CombatRules.tp_earned);
## - every fifth level adds +1 to all five attributes (not allocated, so it earns no TP);
## - no HP/MP refill on level; unspent points stay on this sheet until spent (outside combat).
## Spending goes through a plan ({"attributes": {id: points}, "training": {id: ranks}}) that is
## previewed with preview() and applied only by apply_plan() (the Level Up page's Confirm).
##
## The approved illustrative STR build (TACTICAL_COMBAT_DESIGN.md, Dec 11) is `benchmark(level)`.
## A new game starts from benchmark(1): the build's level-1 allocation (+8 STR, +4 END) already
## applied, 0 attribute points and 2 TP unspent.

const EQUIPMENT_DIR := "res://data/combat/equipment/"
## Stalker, 2026-12-14: for status-effect testing Rascal fights with an ice sword (frost buildup
## equal to its damage). Level 1 gets the ice sword (the starting sword's numbers); later levels get
## an icy copy of their graded sword. Set false to return to the plain benchmark loadout.
const TEST_ICE_SWORD := true

## Innate value of each attribute (author approval: STR/END/DEX/INT/SKL 5 each).
const INNATE := 5.0
## Bonus allocatable attribute points at character creation, on top of the level-1 grant of 2.
const STARTING_BONUS_POINTS := 10
const ATTRIBUTE_IDS := [&"str", &"end", &"dex", &"int", &"skl"]

## Survives map changes like PlayerStats.persistent_stats. reset_persistent() for a new character.
static var persistent: HeroSheet

## Hero level this sheet's budgets and milestone increases have been granted for. Follows
## progression.level() through sync_level() (called on Progression.leveled_up).
var level := 1
## Effective attributes (innate + allocated + fifth-level increases, multiplier 1.0).
var str_attr := 13.0
var end_attr := 9.0
var dex_attr := 5.0
var int_attr := 5.0
var skl_attr := 5.0
## Attribute points allocated so far, by attribute id (innate and milestone points excluded).
var allocated := {&"str": 0, &"end": 0, &"dex": 0, &"int": 0, &"skl": 0}
## Purchased training ranks by HeroTraining option id.
var training := {HeroTraining.MANA_CAPACITY: 0, HeroTraining.AGILITY: 0, HeroTraining.ACCURACY: 0,
	HeroTraining.HP: 0, HeroTraining.ARMOR: 0, HeroTraining.DAMAGE: 0}
var weapon: CombatEquipmentDef
var armor: CombatEquipmentDef
var progression := Progression.new()


func _init() -> void:
	progression.leveled_up.connect(_on_leveled_up)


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
	h.allocated[&"str"] = 8 + (p_level - 1)
	h.allocated[&"end"] = 4 + (p_level - 1)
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


## Maximum HP: natural HP plus purchased HP (HeroTraining.trained_hp: current-level benefit, capped).
func max_hp() -> int:
	return natural_hp() + trained_hp()


func natural_hp() -> int:
	return CombatRules.natural_hp(end_attr)


func trained_hp() -> int:
	return HeroTraining.trained_hp(ranks(HeroTraining.HP), level, natural_hp(), int(allocated.get(&"skl", 0)))


## Maximum MP: floor(END) + 10 compensation + 5 per Mana Capacity rank (CombatRules.max_mp).
func max_mp() -> int:
	return CombatRules.max_mp(end_attr, ranks(HeroTraining.MANA_CAPACITY))


func weapon_rating() -> int:
	return weapon.rating() if weapon else 0


## Share of worn equipment AR that counts (Codex C8, Dec 12; Morrie's Dec 16 training brief):
## effective AR = 0.5 x equipment AR + trained AR, rounded down once. Stalker approved Dec 17.
const WORN_ARMOR_SHARE := 0.5


## Armor rating: half of worn equipment AR plus trained AR at full value, rounded down once.
func armor_rating() -> int:
	var trained := HeroTraining.armor_per_rank(level) * maxi(0, ranks(HeroTraining.ARMOR))
	return floori(worn_armor_value() + trained + 0.000001)


## Worn equipment AR after the worn-armor share (may be fractional; only the total is rounded).
func worn_armor_value() -> float:
	return WORN_ARMOR_SHARE * equipment_armor()


func equipment_armor() -> int:
	return armor.rating() if armor else 0


func trained_armor() -> int:
	return HeroTraining.trained_armor(ranks(HeroTraining.ARMOR), level)


func weapon_ap() -> int:
	return weapon.ap if weapon else 0


## Raw physical damage of a landed hit: STR contribution + weapon rating + trained Damage, rounded
## down once.
func raw_hit() -> int:
	return maxi(0, floori(CombatRules.strength_contribution(str_attr) + weapon_rating() + trained_damage()))


## Raw hit without trained Damage: the basis of status buildup (Damage training does not raise it).
func untrained_raw_hit() -> int:
	return CombatRules.raw_damage_str(str_attr, weapon_rating())


func trained_damage() -> int:
	return HeroTraining.trained_damage(ranks(HeroTraining.DAMAGE), level)


## Attack bonus: the attribute bonus plus purchased Accuracy (+1 per rank, added once).
func attack_bonus() -> int:
	return CombatRules.attack_attribute_bonus(str_attr, dex_attr) + maxi(0, ranks(HeroTraining.ACCURACY))


func agility() -> int:
	return CombatRules.agility_total(end_attr, dex_attr, ranks(HeroTraining.AGILITY))


func reach_tiles() -> int:
	return weapon.reach_tiles if weapon else 1


# --- Attributes -----------------------------------------------------------------------------

func attr(id: StringName) -> float:
	match id:
		&"str": return str_attr
		&"end": return end_attr
		&"dex": return dex_attr
		&"int": return int_attr
		&"skl": return skl_attr
	return 0.0


func set_attr(id: StringName, v: float) -> void:
	match id:
		&"str": str_attr = v
		&"end": end_attr = v
		&"dex": dex_attr = v
		&"int": int_attr = v
		&"skl": skl_attr = v


## +1 to all five attributes per fifth level reached (levels 5, 10, ...).
func milestone_points() -> int:
	return level / 5


# --- Progression budgets --------------------------------------------------------------------

## Grants every level `progression` has reached since the last sync: the +1-to-all increase at each
## fifth level. Attribute points and TP follow from `level` itself. No HP/MP refill. Returns the
## number of levels granted.
func sync_level() -> int:
	var target := progression.level()
	var gained := 0
	while level < target:
		level += 1
		gained += 1
		if level % 5 == 0:
			for id: StringName in ATTRIBUTE_IDS:
				set_attr(id, attr(id) + 1.0)
	return gained


func _on_leveled_up(_new_level: int) -> void:
	sync_level()


func attribute_points_earned() -> int:
	return CombatRules.attribute_points_earned(level, STARTING_BONUS_POINTS)


func attribute_points_spent() -> int:
	var total := 0
	for id: StringName in allocated:
		total += int(allocated[id])
	return total


func unspent_attribute_points() -> int:
	return attribute_points_earned() - attribute_points_spent()


func tp_earned() -> int:
	return CombatRules.tp_earned(level, int(allocated.get(&"skl", 0)))


func tp_spent() -> int:
	return HeroTraining.total_cost(training)


func unspent_tp() -> int:
	return tp_earned() - tp_spent()


func ranks(id: StringName) -> int:
	return int(training.get(id, 0))


# --- Spending plans -------------------------------------------------------------------------

## A copy of this sheet (attributes, allocation, training, level, equipment, XP).
func copy() -> HeroSheet:
	var h := HeroSheet.new()
	h.level = level
	for id: StringName in ATTRIBUTE_IDS:
		h.set_attr(id, attr(id))
	h.allocated = allocated.duplicate()
	h.training = training.duplicate()
	h.weapon = weapon
	h.armor = armor
	h.progression.xp = progression.xp
	return h


## The sheet as it would be after `plan`, without checking it (the Level Up page's preview).
func preview(plan: Dictionary) -> HeroSheet:
	var h := copy()
	h._apply(plan)
	return h


## Why `plan` cannot be applied, or "" when it can. Attribute points first: Skill allocated in the
## plan raises the TP budget the plan's training may spend ("allocate the attribute points before
## calculating your final budgets", Codex character guide).
func plan_error(plan: Dictionary) -> String:
	var attrs: Dictionary = plan.get("attributes", {})
	var train: Dictionary = plan.get("training", {})
	var points := 0
	for id: StringName in attrs:
		if not id in ATTRIBUTE_IDS:
			return "Unknown attribute %s" % id
		if int(attrs[id]) < 0:
			return "Allocated points cannot be taken back here"
		points += int(attrs[id])
	if points > unspent_attribute_points():
		return "Not enough attribute points"
	var after := preview({"attributes": attrs})
	var cost := 0
	for id: StringName in train:
		if not id in HeroTraining.OPTIONS:
			return "Unknown training %s" % id
		var add := int(train[id])
		if add < 0:
			return "Purchased ranks cannot be taken back here"
		var c := HeroTraining.cost_between(id, ranks(id), ranks(id) + add)
		if c < 0:
			return "%s has no rank %d" % [HeroTraining.label(id), ranks(id) + add]
		cost += c
	if cost > after.unspent_tp():
		return "Not enough training points"
	# A partly effective HP rank is allowed; one that adds no health (cap reached) is not.
	var hp_add := int(train.get(HeroTraining.HP, 0))
	if hp_add > 0:
		var full := after.preview({"training": train})
		var less := train.duplicate()
		less[HeroTraining.HP] = hp_add - 1
		if full.trained_hp() <= after.preview({"training": less}).trained_hp():
			return "Another Health rank would add no health (purchased health is at its cap)"
	return ""


## Applies `plan` if it is valid. Returns "" on success, otherwise the reason (nothing changes).
func apply_plan(plan: Dictionary) -> String:
	var err := plan_error(plan)
	if err == "":
		_apply(plan)
	return err


func _apply(plan: Dictionary) -> void:
	var attrs: Dictionary = plan.get("attributes", {})
	for id: StringName in attrs:
		var n := int(attrs[id])
		allocated[id] = int(allocated.get(id, 0)) + n
		set_attr(id, attr(id) + n)
	var train: Dictionary = plan.get("training", {})
	for id: StringName in train:
		training[id] = ranks(id) + int(train[id])
