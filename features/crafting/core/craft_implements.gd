class_name CraftImplements
## Builds the implements a step hands to its minigame: Rascal's best tool of each design the
## step uses, the station, and each of the station's parts.

static func tool(rules: CraftRules, design: StringName, item_id: StringName, grade: int, copy_index: int = 0) -> CraftImplement:
	var imp := CraftImplement.new()
	imp.copy_index = copy_index
	imp.role = design
	imp.kind = CraftImplement.Kind.TOOL
	imp.item_id = item_id
	imp.display_name = CraftItems.base_name(item_id)
	# `grade` stays the item's own grade (wear is kept per grade), but every tool works at one
	# standard quality and shows no grade (one tool per job, no quality tiers, Dec 17).
	imp.grade = grade
	imp.grade_label = ""
	var standard := rules.tools.standard_tool_grade
	imp.power = rules.grades.power(standard)
	imp.precision = rules.grades.precision(standard)
	var d := CraftItems.def(item_id)
	if d is CraftItemDef:
		imp.material = rules.materials.find(d.material)
	imp.set_scale(rules.grades)
	return imp


static func station(rules: CraftRules, st: CraftStation) -> CraftImplement:
	var tier := rules.stations.find(st.tier_id)
	var imp := CraftImplement.new()
	imp.role = st.def.id
	imp.kind = CraftImplement.Kind.STATION
	imp.display_name = st.def.display_name
	imp.grade = tier.like_grade
	imp.grade_label = tier.display_name
	imp.power = tier.power
	imp.precision = tier.precision
	imp.tolerance = tier.tolerance
	imp.values = tier.values
	imp.set_scale(rules.grades)
	return imp


## A station part: the fitted item if there is one, otherwise the built-in part at the
## station's tier.
static func part(rules: CraftRules, st: CraftStation, slot: StringName) -> CraftImplement:
	var fitted: Dictionary = st.parts.get(slot, {})
	if not fitted.is_empty():
		var imp := tool(rules, slot, fitted.item_id, fitted.grade)
		imp.kind = CraftImplement.Kind.PART
		imp.values = rules.stations.find(st.tier_id).values
		imp.tolerance = rules.stations.find(st.tier_id).tolerance
		return imp
	var built_in := station(rules, st)
	built_in.role = slot
	built_in.kind = CraftImplement.Kind.PART
	built_in.display_name = st.def.part_names.get(slot, String(slot).capitalize())
	return built_in


## A neutral implement for a role nothing fills. Best grade, flagged `missing`.
static func stand_in(rules: CraftRules, role: StringName) -> CraftImplement:
	var imp := CraftImplement.new()
	imp.role = role
	imp.display_name = String(role).capitalize()
	imp.grade = CraftGrade.S
	imp.grade_label = "none"
	imp.missing = true
	imp.set_scale(rules.grades)
	return imp


## Every implement for a step: {role -> CraftImplement}. `missing` receives a plain-language
## line for each tool or station the step needs and Rascal lacks.
static func for_step(rules: CraftRules, workshop: CraftWorkshop, carried: Inventory, step: CraftStepDef, missing: Array[String] = [], workpiece: CraftMaterialDef = null) -> Dictionary:
	var out := {}
	for design in step.tools:
		var best := workshop.best_tool(design, carried, workpiece) if workshop != null else {}
		if best.is_empty():
			missing.append("Needs a %s." % String(design).replace("_", " "))
			out[design] = stand_in(rules, design)
		else:
			out[design] = tool(rules, design, best.item_id, best.grade, best.get("index", 0))
	if step.station != &"":
		var st := workshop.station(step.station) if workshop != null else null
		if st == null:
			missing.append("Needs a %s." % String(step.station).replace("_", " "))
			out[step.station] = stand_in(rules, step.station)
		else:
			out[step.station] = station(rules, st)
			for slot in st.def.part_slots:
				out[slot] = part(rules, st, slot)
	return out
