class_name HeroStats
extends RefCounted
## What the Hero page shows about Rascal, read from the game's own rules: his attributes, the
## numbers derived from them and, for each number, the contributions that add up to it. Every
## value comes from HeroSheet, CombatRules, CombatEquipmentDef, CarryLoad / InventoryConfig or the
## survival settings; this file only takes those results apart for display and never decides an
## outcome. tests/unit/test_character_screen.gd checks each total against the rule it explains.
##
## Not here, because the game has no rules for them yet: unspent attribute points, allocation and
## its confirmation, innate versus allocated split, training points and their previews, advisory
## builds. Add them here when the rules land in code (docs/DEVLOG.md, N03).
##
## A derived number is a Dictionary:
##   id         &"health", &"mana", &"damage", &"attack", &"agility", &"defense", &"armor", &"carry"
##   label      "Health"
##   text       the value as shown ("151", "+0", "540 lb")
##   value      the value as a number (for tests)
##   parts      Array of [label, amount text, detail] adding up to the value
##   result     one line on how the parts become the value ("" when they simply add up)
##   per_point  lines on what one more attribute point would change (computed by the rules)
##   note       one extra line ("" when none)

const ATTRIBUTES := [
	[&"str", "Strength", "STR"],
	[&"end", "Endurance", "END"],
	[&"dex", "Dexterity", "DEX"],
	[&"int", "Intellect", "INT"],
	[&"skl", "Skill", "SKL"],
]
const DERIVED_ORDER := [&"health", &"mana", &"damage", &"attack", &"agility", &"defense", &"armor", &"carry"]
## How far the "next bonus at" search looks before giving up (attribute points).
const NEXT_SEARCH := 200


static func attr(hero: HeroSheet, id: StringName) -> float:
	match id:
		&"str": return hero.str_attr
		&"end": return hero.end_attr
		&"dex": return hero.dex_attr
		&"int": return hero.int_attr
		&"skl": return hero.skl_attr
	return 0.0


static func set_attr(hero: HeroSheet, id: StringName, v: float) -> void:
	match id:
		&"str": hero.str_attr = v
		&"end": hero.end_attr = v
		&"dex": hero.dex_attr = v
		&"int": hero.int_attr = v
		&"skl": hero.skl_attr = v


static func attr_label(id: StringName) -> String:
	for a: Array in ATTRIBUTES:
		if a[0] == id:
			return a[1]
	return String(id)


static func fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


static func signed(v: float) -> String:
	return ("+" if v >= 0.0 else "") + fmt(v)


## A copy of the sheet's attributes and equipment (for the "what does this attribute feed" probe).
static func copy(hero: HeroSheet) -> HeroSheet:
	var h := HeroSheet.new()
	h.level = hero.level
	for a: Array in ATTRIBUTES:
		set_attr(h, a[0], attr(hero, a[0]))
	h.codex_mp = hero.codex_mp
	h.weapon = hero.weapon
	h.armor = hero.armor
	return h


## The five attributes: [{id, label, short, value, text, feeds}], where `feeds` lists the derived
## numbers that change when the attribute changes, found by asking the rules (a raised copy of the
## sheet), not from a hand-written table.
static func attributes(hero: HeroSheet, inv_cfg: InventoryConfig = null, mana_max: float = -1.0) -> Array[Dictionary]:
	var base := values(hero, inv_cfg, mana_max)
	var out: Array[Dictionary] = []
	for a: Array in ATTRIBUTES:
		var probe := copy(hero)
		# A large step, so rounded-down bonuses that need 20 points still show they depend on it.
		set_attr(probe, a[0], attr(hero, a[0]) + 40.0)
		var raised := values(probe, inv_cfg, mana_max)
		var feeds: Array[String] = []
		for id: StringName in DERIVED_ORDER:
			if not is_equal_approx(float(raised[id]), float(base[id])):
				feeds.append(label_of(id))
		out.append({
			"id": a[0], "label": a[1], "short": a[2], "value": attr(hero, a[0]),
			"text": fmt(attr(hero, a[0])), "feeds": feeds,
		})
	return out


static func label_of(id: StringName) -> String:
	return {
		&"health": "Health", &"mana": "Mana", &"damage": "Weapon damage", &"attack": "Attack bonus",
		&"agility": "Agility", &"defense": "Defense", &"armor": "Armor", &"carry": "Carrying capacity",
	}.get(id, String(id))


## Just the derived values by id (what the rules return).
static func values(hero: HeroSheet, inv_cfg: InventoryConfig = null, mana_max: float = -1.0) -> Dictionary:
	var cfg := inv_cfg if inv_cfg != null else _inventory_config()
	return {
		&"health": hero.max_hp(),
		&"mana": _mana(hero, mana_max),
		&"damage": hero.raw_hit(),
		&"attack": hero.attack_bonus(),
		&"agility": hero.agility(),
		&"defense": CombatRules.defense_target(hero.agility(), 0),
		&"armor": hero.armor_rating(),
		&"carry": CarryLoad.capacity_for(hero, cfg),
	}


## Every derived number with its breakdown, in DERIVED_ORDER.
static func derived(hero: HeroSheet, inv_cfg: InventoryConfig = null, mana_max: float = -1.0) -> Array[Dictionary]:
	var cfg := inv_cfg if inv_cfg != null else _inventory_config()
	return [
		_health(hero), _mana_row(hero, mana_max), _damage(hero), _attack(hero), _agility(hero),
		_defense(hero), _armor(hero), _carry(hero, cfg),
	]


static func _inventory_config() -> InventoryConfig:
	return load(Inventory.CONFIG_PATH)


static func _mana(hero: HeroSheet, mana_max: float) -> float:
	return mana_max if mana_max >= 0.0 else float(hero.codex_mp)


static func _row(id: StringName, value: float, text: String, parts: Array, result: String = "",
		per_point: Array[String] = [], note: String = "") -> Dictionary:
	return {
		"id": id, "label": label_of(id), "value": value, "text": text, "parts": parts,
		"result": result, "per_point": per_point, "note": note,
	}


# --- Each number ------------------------------------------------------------------------------

static func _health(h: HeroSheet) -> Dictionary:
	var base := CombatRules.natural_hp(0.0)
	var total := h.max_hp()
	var per := CombatRules.natural_hp(h.end_attr + 1.0) - total
	return _row(&"health", total, str(total), [
		["Base", str(base), ""],
		["Endurance %s" % fmt(h.end_attr), signed(total - base), ""],
	], "", ["%s health for each Endurance point" % signed(per)])


static func _mana_row(h: HeroSheet, mana_max: float) -> Dictionary:
	var v := _mana(h, mana_max)
	var source := "Survival setting" if mana_max >= 0.0 else "Combat benchmark table"
	return _row(&"mana", v, fmt(v), [[source, fmt(v), ""]], "", [] as Array[String],
		"No attribute adds mana yet.")


static func _damage(h: HeroSheet) -> Dictionary:
	var base := CombatRules.strength_contribution(0.0)
	var from_str := CombatRules.strength_contribution(h.str_attr) - base
	var wr := h.weapon_rating()
	var total := h.raw_hit()
	var parts := [
		["Base", fmt(base), ""],
		["Strength %s" % fmt(h.str_attr), signed(from_str), ""],
		["Weapon rating", signed(wr), _rating_detail(h.weapon)],
	]
	var sum := base + from_str + wr
	var result := "" if is_equal_approx(sum, total) else "%s, rounded down" % fmt(sum)
	var per := CombatRules.strength_contribution(h.str_attr + 1.0) - CombatRules.strength_contribution(h.str_attr)
	var note := ""
	if h.weapon != null:
		note = "%s: %s, armor piercing %d, reach %d" % [h.weapon.display_name, String(h.weapon.form),
			h.weapon_ap(), h.reach_tiles()]
	return _row(&"damage", total, str(total), parts, result,
		["%s damage for each Strength point" % signed(per)], note)


static func _attack(h: HeroSheet) -> Dictionary:
	var total := h.attack_bonus()
	var parts := [
		["Strength", fmt(h.str_attr), ""],
		["Half of Dexterity %s" % fmt(h.dex_attr), signed(h.dex_attr / 2.0), ""],
	]
	var lines := _next_lines(h, total, func(x: HeroSheet) -> int: return x.attack_bonus(), [&"str", &"dex"])
	return _row(&"attack", total, signed(total), parts,
		"%s gives %s" % [fmt(h.str_attr + h.dex_attr / 2.0), signed(total)], lines,
		"Added to every attack roll.")


static func _agility(h: HeroSheet) -> Dictionary:
	var total := h.agility()
	var parts := [
		["Endurance", fmt(h.end_attr), ""],
		["Half of Dexterity %s" % fmt(h.dex_attr), signed(h.dex_attr / 2.0), ""],
	]
	var lines := _next_lines(h, total, func(x: HeroSheet) -> int: return x.agility(), [&"end", &"dex"])
	return _row(&"agility", total, signed(total), parts,
		"%s gives %s" % [fmt(h.end_attr + h.dex_attr / 2.0), signed(total)], lines,
		"Raises the defense enemies must roll against.")


static func _defense(h: HeroSheet) -> Dictionary:
	var base := CombatRules.defense_target(0, 0)
	var total := CombatRules.defense_target(h.agility(), 0)
	return _row(&"defense", total, str(total), [
		["Base", str(base), ""],
		["Agility", signed(total - base), ""],
	], "", [] as Array[String], "What an enemy's attack roll must reach. Pressure lowers it in combat.")


static func _armor(h: HeroSheet) -> Dictionary:
	var total := h.armor_rating()
	var name := h.armor.display_name if h.armor != null else "No armor"
	return _row(&"armor", total, str(total), [[name, str(total), _rating_detail(h.armor)]], "",
		[] as Array[String], "Taken off each hit's damage, less the attacker's armor piercing.")


static func _carry(h: HeroSheet, cfg: InventoryConfig) -> Dictionary:
	var total := CarryLoad.capacity_for(h, cfg)
	var parts := [
		["Strength and Endurance %s" % fmt(h.str_attr + h.end_attr), CarryLoad.format_lb(cfg.str_end_lb * (h.str_attr + h.end_attr)),
			"%s lb each" % fmt(cfg.str_end_lb)],
		["Dexterity and Intellect %s" % fmt(h.dex_attr + h.int_attr), CarryLoad.format_lb(cfg.dex_int_lb * (h.dex_attr + h.int_attr)),
			"%s lb each" % fmt(cfg.dex_int_lb)],
	]
	if cfg.bonus_lb != 0.0:
		parts.append(["Bags", CarryLoad.format_lb(cfg.bonus_lb), ""])
	return _row(&"carry", total, CarryLoad.format_lb(total), parts, "", [] as Array[String],
		"Past it Rascal slows down; the load bar shows each step.")


## "Base 16 at grade B, x0.75 for grade C" or "fixed rating" for the exceptional starting gear.
static func _rating_detail(e: CombatEquipmentDef) -> String:
	if e == null:
		return ""
	if e.rating_override >= 0:
		return "%s, fixed" % e.display_name
	var mult: float = CombatRules.GRADE_MULTIPLIER.get(e.grade, 1.0)
	return "%s, grade %s: %d x %s" % [e.display_name, String(e.grade), e.base_rating, fmt(mult) if mult == roundf(mult) else str(mult)]


## Where the next +1 of a rounded-down bonus comes from: for each attribute, the value it would
## need (the others unchanged). Asks the rule itself, one point at a time.
static func _next_lines(h: HeroSheet, now: int, rule: Callable, ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in ids:
		var probe := copy(h)
		for step in range(1, NEXT_SEARCH + 1):
			set_attr(probe, id, attr(h, id) + step)
			if rule.call(probe) > now:
				out.append("Next %s at %s %s" % [signed(now + 1), attr_label(id), fmt(attr(h, id) + step)])
				break
	if out.is_empty():
		out.append("Highest bonus reached")
	return out
