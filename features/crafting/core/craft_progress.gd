class_name CraftProgress
extends RefCounted
## Everything crafting remembers about Rascal: records, XP, levels, learned transmutations and
## silver. One object that survives expeditions and is ready to be saved (to_dict / from_dict).

signal changed
signal xp_gained(profession: StringName, amount: int, total: int)
signal level_changed(profession: StringName, level: int)
signal silver_changed(silver: float)

## profession -> {tier -> XP earned in that tier}.
var xp: Dictionary = {}
## "recipe/step" -> best grade reached by hand. This is what XP is paid on.
var best_manual: Dictionary = {}
## "recipe/step" -> Array[CraftRecord] set by hand, best grade first.
var records: Dictionary = {}
## "recipe/step" -> the CraftRecord set by transmutation (at most one).
var transmute_records: Dictionary = {}
## Operations whose transmutation ability Rascal has learned: operation -> true.
var transmutations: Dictionary = {}
## Rascal's silver, to two decimal places (COMMERCE_DESIGN.md). The shop thread owns the rules
## and grants the starting amount; a new game starts at 0 here. It lives here so there is one
## object to save.
var silver: float = 0.0:
	set(v):
		var snapped := snappedf(v, 0.01)
		if snapped != silver:
			silver = snapped
			silver_changed.emit(silver)
			changed.emit()

var _serial := 0


static func key(recipe_id: StringName, step_id: StringName) -> String:
	return "%s/%s" % [recipe_id, step_id]


# --- XP and levels ----------------------------------------------------------------------------

## The best grade reached by hand for a step (NONE if never passed).
func best_manual_grade(recipe_id: StringName, step_id: StringName) -> int:
	return best_manual.get(key(recipe_id, step_id), CraftGrade.NONE)


## Pays XP for reaching `grade` by hand for the first time, or improving on it. Returns the XP
## gained (0 for repeats of a grade already reached, or lower).
func award_manual(rules: CraftRules, catalog: CraftCatalog, recipe: CraftRecipe, step: CraftStepDef, grade: int) -> int:
	var k := key(recipe.id, step.id)
	var old: int = best_manual.get(k, CraftGrade.NONE)
	if grade < CraftGrade.C or grade <= old:
		return 0
	best_manual[k] = grade
	var cfg := rules.records_xp
	var gained := cfg.xp_paid_at(step.xp_value, grade) - cfg.xp_paid_at(step.xp_value, old)
	if gained > 0:
		var level_before := level(rules, catalog, recipe.profession)
		if not xp.has(recipe.profession):
			xp[recipe.profession] = {}
		xp[recipe.profession][recipe.tier] = xp[recipe.profession].get(recipe.tier, 0) + gained
		xp_gained.emit(recipe.profession, gained, total_xp(recipe.profession))
		var level_after := level(rules, catalog, recipe.profession)
		if level_after != level_before:
			level_changed.emit(recipe.profession, level_after)
	changed.emit()
	return maxi(gained, 0)


func tier_xp(profession: StringName, tier: StringName) -> int:
	return xp.get(profession, {}).get(tier, 0)


func total_xp(profession: StringName) -> int:
	var total := 0
	for v in xp.get(profession, {}).values():
		total += v
	return total


## Profession level, 1 to max_level. Each tier spans levels_per_tier levels; a tier's levels are
## spread evenly over tier_unlock_share of its total XP, so finishing them opens the next tier.
func level(rules: CraftRules, catalog: CraftCatalog, profession: StringName = &"blacksmithing") -> int:
	return level_info(rules, catalog, profession).level


## {level, tier, tier_name, tier_xp, tier_total, xp_per_level, xp_into_level, next_tier_at}
## for the tier Rascal is currently working through.
func level_info(rules: CraftRules, catalog: CraftCatalog, profession: StringName = &"blacksmithing") -> Dictionary:
	var cfg := rules.records_xp
	var lvl := 1
	var info := {"level": 1, "tier": &"", "tier_name": "", "tier_xp": 0, "tier_total": 0,
		"xp_per_level": 0.0, "xp_into_level": 0.0, "next_tier_at": 0.0}
	for tier in cfg.tier_order:
		var total := catalog.tier_total_xp(tier, profession)
		if total <= 0:
			break
		var per_level := total * cfg.tier_unlock_share / maxi(cfg.levels_per_tier, 1)
		var earned := tier_xp(profession, tier)
		var gained := mini(cfg.levels_per_tier, floori(earned / per_level + 0.0001)) if per_level > 0.0 else 0
		lvl += gained
		info.tier = tier
		info.tier_name = cfg.tier_names.get(tier, String(tier).capitalize())
		info.tier_xp = earned
		info.tier_total = total
		info.xp_per_level = per_level
		info.xp_into_level = earned - gained * per_level
		info.next_tier_at = total * cfg.tier_unlock_share
		if gained < cfg.levels_per_tier:
			break
	info.level = mini(lvl, cfg.max_level)
	return info


## True once Rascal's level has reached the first level of the recipe's tier.
func tier_unlocked(rules: CraftRules, catalog: CraftCatalog, profession: StringName, tier: StringName) -> bool:
	var i := rules.records_xp.tier_order.find(tier)
	if i <= 0:
		return true
	return level(rules, catalog, profession) >= i * rules.records_xp.levels_per_tier + 1


# --- Records ----------------------------------------------------------------------------------

## Manual records for a step, best grade first (cheapest first within a grade).
func records_for(recipe_id: StringName, step_id: StringName) -> Array[CraftRecord]:
	var out: Array[CraftRecord] = []
	out.assign(records.get(key(recipe_id, step_id), []))
	return out


func transmute_record(recipe_id: StringName, step_id: StringName) -> CraftRecord:
	return transmute_records.get(key(recipe_id, step_id))


## Stores a record and trims the list to records_kept_per_step. Kept automatically: the best
## grade, and the cheapest at each grade. Pinned records are never dropped. Returns true if the
## new record was kept.
func add_record(cfg: CraftRecordsXpConfig, record: CraftRecord) -> bool:
	_serial += 1
	record.serial = _serial
	var k := key(record.recipe_id, record.step_id)
	if record.transmuted:
		transmute_records[k] = record
		changed.emit()
		return true
	var list: Array = records.get(k, [])
	list.append(record)
	# One unpinned record per grade: the cheapest (the older one on a tie).
	var kept: Array = []
	for r: CraftRecord in list:
		if r.pinned:
			kept.append(r)
			continue
		var rival_index := -1
		for i in kept.size():
			if not kept[i].pinned and kept[i].grade == r.grade:
				rival_index = i
		if rival_index < 0:
			kept.append(r)
		elif r.cheaper_than(kept[rival_index]):
			kept[rival_index] = r
	kept.sort_custom(_better_first)
	# Over the limit: drop unpinned records from the worst grade up, never the best one.
	var i := kept.size() - 1
	while kept.size() > maxi(cfg.records_kept_per_step, 1) and i > 0:
		if not kept[i].pinned:
			kept.remove_at(i)
		i -= 1
	records[k] = kept
	changed.emit()
	return kept.has(record)


func set_pinned(record: CraftRecord, pinned: bool) -> void:
	record.pinned = pinned
	changed.emit()


func forget_record(record: CraftRecord) -> void:
	var k := key(record.recipe_id, record.step_id)
	if record.transmuted:
		transmute_records.erase(k)
	elif records.has(k):
		records[k].erase(record)
	changed.emit()


static func _better_first(a: CraftRecord, b: CraftRecord) -> bool:
	if a.grade != b.grade:
		return a.grade > b.grade
	if a.cheaper_than(b):
		return true
	if b.cheaper_than(a):
		return false
	return a.serial < b.serial


# --- Transmutation ----------------------------------------------------------------------------

func knows_transmutation(operation: StringName) -> bool:
	return transmutations.get(operation, false)


func learn_transmutation(operation: StringName, known: bool = true) -> void:
	if known:
		transmutations[operation] = true
	else:
		transmutations.erase(operation)
	changed.emit()


# --- Saving -----------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var recs := {}
	for k in records:
		recs[k] = records[k].map(func(r: CraftRecord) -> Dictionary: return r.to_dict())
	var trans := {}
	for k in transmute_records:
		trans[k] = transmute_records[k].to_dict()
	var xp_out := {}
	for p in xp:
		xp_out[String(p)] = {}
		for t in xp[p]:
			xp_out[String(p)][String(t)] = xp[p][t]
	return {
		"xp": xp_out, "best_manual": best_manual.duplicate(), "records": recs,
		"transmute_records": trans, "transmutations": transmutations.keys().map(func(o: StringName) -> String: return String(o)),
		"silver": silver, "serial": _serial,
	}


static func from_dict(d: Dictionary) -> CraftProgress:
	var p := CraftProgress.new()
	for prof in d.get("xp", {}):
		p.xp[StringName(prof)] = {}
		for t in d.xp[prof]:
			p.xp[StringName(prof)][StringName(t)] = int(d.xp[prof][t])
	for k in d.get("best_manual", {}):
		p.best_manual[k] = int(d.best_manual[k])
	for k in d.get("records", {}):
		p.records[k] = d.records[k].map(func(r: Dictionary) -> CraftRecord: return CraftRecord.from_dict(r))
	for k in d.get("transmute_records", {}):
		p.transmute_records[k] = CraftRecord.from_dict(d.transmute_records[k])
	for o in d.get("transmutations", []):
		p.transmutations[StringName(o)] = true
	p.silver = float(d.get("silver", 0.0))
	p._serial = int(d.get("serial", 0))
	return p
