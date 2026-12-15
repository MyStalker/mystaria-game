class_name XpTracks
extends RefCounted
## One list of every kind of experience Rascal earns, in the same shape, so one widget (UiXpBar)
## shows them all: combat XP (Progression), mining XP and each crafting profession. A new skill
## is one more entry in all(); nothing in the UI changes.
##
## Each track is a Dictionary:
##   id        &"combat", &"mining", &"blacksmithing"
##   label     "Combat"
##   kind      &"combat" or &"skill" (the bar colour and the frame)
##   level     current level (1+)
##   into      XP earned inside the current level
##   needed    XP the current level takes (0 = max level)
##   total     XP earned in all
##   icon      UiTheme texture id for the track's symbol (placeholder art falls back to `item`)
##   item      item id whose icon stands in until the symbol is painted
##   detail    one extra line for the tooltip ("" when none)

const ORDER := [&"combat", &"mining", &"blacksmithing"]


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in ORDER:
		var t := track(id)
		if not t.is_empty():
			out.append(t)
	return out


static func track(id: StringName) -> Dictionary:
	match id:
		&"combat":
			return combat()
		&"mining":
			return mining()
		&"blacksmithing":
			return crafting(&"blacksmithing", "Blacksmithing", &"boughsteel_pickaxe")
	return {}


static func combat() -> Dictionary:
	var hero := HeroSheet.get_persistent()
	var xp := hero.progression.xp
	var lvl := hero.progression.level()
	var start := CombatRules.xp_for_level(lvl)
	return {
		"id": &"combat", "label": "Combat", "kind": &"combat", "level": lvl,
		"into": xp - start, "needed": CombatRules.xp_to_next(lvl), "total": xp,
		"icon": "icon_xp_combat", "item": &"sword",
		"detail": "From defeating enemies (once each) and completing contracts.",
	}


static func mining() -> Dictionary:
	var cfg: MiningConfig = MiningFeature.CONFIG
	var xp := MiningFeature.persistent_xp
	var lvl := 1
	var need := maxi(cfg.xp_first_level, 1)
	var into := xp
	while into >= need:
		into -= need
		lvl += 1
		need = maxi(roundi(need * cfg.xp_growth), 1)
	return {
		"id": &"mining", "label": "Mining", "kind": &"skill", "level": lvl,
		"into": into, "needed": need, "total": xp,
		"icon": "icon_skill_mining", "item": &"basic_pickaxe",
		"detail": "From breaking rock and ore. (Provisional level curve.)",
	}


static func crafting(profession: StringName, label: String, item: StringName) -> Dictionary:
	var progress := CraftingFeature.progress()
	var rules := CraftRules.load_default()
	var catalog := CraftCatalog.load_default()
	var info := progress.level_info(rules, catalog, profession)
	var max_level := rules.records_xp.max_level
	var at_max: bool = info.level >= max_level
	# Rounded down, and never shown as a full bar before the level is actually reached.
	var needed := maxi(roundi(info.xp_per_level), 1)
	var into := mini(floori(info.xp_into_level + 0.0001), needed - 1)
	var detail := "Tier: %s" % info.tier_name if String(info.tier_name) != "" else ""
	return {
		"id": profession, "label": label, "kind": &"skill", "level": info.level,
		"into": 0 if at_max else into,
		"needed": 0 if at_max else needed,
		"total": progress.total_xp(profession),
		"icon": "icon_skill_" + String(profession), "item": item,
		"detail": detail,
	}
