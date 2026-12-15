class_name ProfessionSummary
extends RefCounted
## What the Professions page shows beyond the XP bar, read from the crafting rules and Rascal's
## CraftProgress: the tier guide (which levels each tier spans, the XP earned in it and where the
## next tier opens) and the step records (best grade reached by hand, records kept, and the XP an
## improvement would still pay). Presentation only: levels, XP and records are decided by
## CraftProgress and CraftRecordsXpConfig.
##
## Professions come from XpTracks, so only professions the game implements are listed. A track
## with no crafting recipes (mining) has no tiers or records here.

## The tier guide for a crafting profession: [{id, name, first_level, last_level, earned, total,
## opens_next_at, unlocked, current}] in the rules' tier order.
static func tiers(profession: StringName, progress: CraftProgress = null, rules: CraftRules = null,
		catalog: CraftCatalog = null) -> Array[Dictionary]:
	progress = progress if progress != null else CraftingFeature.progress()
	rules = rules if rules != null else CraftRules.load_default()
	catalog = catalog if catalog != null else CraftCatalog.load_default()
	var cfg := rules.records_xp
	var info := progress.level_info(rules, catalog, profession)
	var out: Array[Dictionary] = []
	for i in cfg.tier_order.size():
		var tier: StringName = cfg.tier_order[i]
		var total := catalog.tier_total_xp(tier, profession)
		if total <= 0:
			continue
		out.append({
			"id": tier, "name": cfg.tier_names.get(tier, String(tier).capitalize()),
			"first_level": i * cfg.levels_per_tier + 1, "last_level": (i + 1) * cfg.levels_per_tier,
			"earned": progress.tier_xp(profession, tier), "total": total,
			"opens_next_at": roundi(total * cfg.tier_unlock_share),
			"unlocked": progress.tier_unlocked(rules, catalog, profession, tier),
			"current": info.tier == tier,
		})
	return out


## Step records by recipe: [{id, name, tier_name, steps: [{id, name, best, xp_value, xp_left,
## records}], xp_left}] for every listed recipe of the profession. Automatic steps and steps worth
## no XP are left out (nothing to improve). `best` is the grade letter reached by hand ("" when
## never passed); `xp_left` is what reaching the top grade would still pay.
static func recipes(profession: StringName, progress: CraftProgress = null, rules: CraftRules = null,
		catalog: CraftCatalog = null) -> Array[Dictionary]:
	progress = progress if progress != null else CraftingFeature.progress()
	rules = rules if rules != null else CraftRules.load_default()
	catalog = catalog if catalog != null else CraftCatalog.load_default()
	var cfg := rules.records_xp
	var top: int = CraftGrade.ITEM_GRADES[CraftGrade.ITEM_GRADES.size() - 1]
	var out: Array[Dictionary] = []
	for r in catalog.recipe_list(true):
		if r.profession != profession:
			continue
		var steps: Array[Dictionary] = []
		var left := 0
		for st in r.steps:
			if st.automatic or st.xp_value <= 0:
				continue
			var best := progress.best_manual_grade(r.id, st.id)
			var step_left := maxi(0, cfg.xp_paid_at(st.xp_value, top) - cfg.xp_paid_at(st.xp_value, best))
			left += step_left
			var kept := progress.records_for(r.id, st.id).size()
			if progress.transmute_record(r.id, st.id) != null:
				kept += 1
			steps.append({
				"id": st.id, "name": st.display_name,
				"best": CraftGrade.letter(best) if CraftGrade.is_pass(best) else "",
				"xp_value": cfg.xp_paid_at(st.xp_value, top), "xp_left": step_left, "records": kept,
			})
		if steps.is_empty():
			continue
		out.append({
			"id": r.id, "name": r.display_name,
			"tier_name": cfg.tier_names.get(r.tier, String(r.tier).capitalize()),
			"steps": steps, "xp_left": left,
		})
	return out


## True when the profession has crafting recipes (and so a tier guide and records).
static func is_crafting(profession: StringName, catalog: CraftCatalog = null) -> bool:
	catalog = catalog if catalog != null else CraftCatalog.load_default()
	for r in catalog.recipe_list(true):
		if r.profession == profession:
			return true
	return false
