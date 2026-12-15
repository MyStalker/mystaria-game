class_name ItemInspection
extends RefCounted
## Builds UiItemTooltip specs from an inventory stack: what the item is, where it comes from and
## what it is for (from the recipes and the terrain that drops it), its properties, a comparison
## with the tool in hand, and the projected load. Presentation only: it reads Defs, the craft
## catalogue and CarryLoad, and changes nothing.
##
## Shared by the pack window, the shop and (later) storage and crafting, so an item reads the
## same everywhere.
##
## ctx keys (all optional):
##   weightless   bool         the stack sits in the Shimmer
##   held         ToolInstance the tool in Rascal's hands (for the comparison)
##   load         CarryLoad    for the burden line
##   load_delta   float        lb the load would change by on the slot's main action
##   delta_label  String       what that action is ("to the Shimmer")
##   flags        Array        corner-marker states in words
##   hints        Array        control hints
##   value        float        appraisal per unit in silver (shown when > 0)
##   offer        float        what a merchant pays per unit (shown when > 0)

const CATEGORY_NAMES := ["Material", "Tool", "Placeable", "Food and medicine"]
const EFFECT_NAMES := { "health": "health", "mana": "mana", "food": "nourishment", "water": "hydration" }

## base item id -> Array of { recipe, step } that consume it / produce it; terrain drops.
static var _uses: Dictionary = {}
static var _made_by: Dictionary = {}
static var _mined_from: Dictionary = {}
static var _indexed := false


static func spec(stack: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	var item: ItemDef = stack.get("item")
	if item == null:
		return {}
	var qty := int(stack.get("qty", 1))
	var base := CraftItems.base_of(item)
	var base_id: StringName = base.id if base != null else item.id
	var grade := InventoryFeature.grade_letter(stack)
	var tool: ToolInstance = stack.get("tool")
	if tool == null:
		tool = _tool_for(item)
	var s := {
		"title": item.display_name,
		"subtitle": CATEGORY_NAMES[clampi(item.category, 0, CATEGORY_NAMES.size() - 1)],
	}
	if grade != &"":
		s.grade = grade
		s.subtitle += "   Quality I"

	var props: Array = []
	if qty > 1:
		props.append(["Quantity", str(qty)])
	if bool(ctx.get("weightless", false)):
		props.append(["Weight", "none in the Shimmer"])
	elif item.weight > 0.0:
		props.append(["Weight", CarryLoad.format_lb(item.weight) + (" each, %s in all" % CarryLoad.format_lb(item.weight * qty) if qty > 1 else "")])
	if tool != null:
		props.append(["Durability", "%d / %d" % [tool.durability, tool.def.max_durability]])
		if tool.def.tool_type == ToolDef.ToolType.PICKAXE:
			props.append(["Mining power", _num(tool.def.mining_power)])
	var value := float(ctx.get("value", 0.0))
	if value > 0.0:
		props.append(["Value", Shop.format_silver(value) + (" each, %s in all" % Shop.format_silver(value * qty) if qty > 1 else "")])
	var offer := float(ctx.get("offer", 0.0))
	if offer > 0.0:
		props.append(["Merchant pays", Shop.format_silver(offer) + " each"])
	if not props.is_empty():
		s.props = props
	if stack.has("water"):
		s.water = water_info(item, stack.water)

	var flags: Array = ctx.get("flags", [])
	if not flags.is_empty():
		s.flags = flags
	var cmp := compare(tool, ctx.get("held"))
	if not cmp.is_empty():
		s.compare = cmp

	var sources := sources_of(base_id)
	var uses := uses_of(base_id, item)
	if not sources.is_empty():
		s.sources = sources.slice(0, 3)
	if not uses.is_empty():
		s.uses = uses.slice(0, 4)
	var diagram := diagram_of(base_id)
	if not diagram.is_empty():
		s.diagram = diagram

	var load: CarryLoad = ctx.get("load")
	var delta := float(ctx.get("load_delta", 0.0))
	if load != null and not is_zero_approx(delta):
		var now := load.carried()
		var then := now + delta
		s.burden = "Load %s → %s %s (%s)" % [_num(now), _num(then), ctx.get("delta_label", ""),
				CarryLoad.TIER_NAMES[load.tier(then)]]
	if not item.description.is_empty():
		s.description = item.description
	var hints: Array = ctx.get("hints", [])
	if not hints.is_empty():
		s.hints = hints
	return s


## Fill and weights of a water payload { "amount": lb of water, "capacity": lb }. Presentation of
## whatever the stack carries; the exact volume/mass conversion is not decided (INVENTORY_DESIGN).
static func water_info(item: ItemDef, water: Dictionary) -> Dictionary:
	var amount := float(water.get("amount", 0.0))
	var cap := maxf(0.001, float(water.get("capacity", amount)))
	return { "fill": amount / cap, "dry": item.weight, "payload": amount, "total": item.weight + amount }


## The comparison rows of `tool` against the held one, or {} when there is nothing to compare.
static func compare(tool: ToolInstance, held: Variant) -> Dictionary:
	if tool == null or not (held is ToolInstance) or held == tool:
		return {}
	var h: ToolInstance = held
	if h.def.tool_type != tool.def.tool_type:
		return {}
	var rows: Array = []
	if tool.def.tool_type == ToolDef.ToolType.PICKAXE:
		rows.append(["Mining power", _num(tool.def.mining_power), _num(h.def.mining_power), _sgn(tool.def.mining_power, h.def.mining_power)])
		rows.append(["Swing", "%.2fs" % tool.def.swing_interval, "%.2fs" % h.def.swing_interval, -_sgn(tool.def.swing_interval, h.def.swing_interval)])
	rows.append(["Durability", str(tool.def.max_durability), str(h.def.max_durability), signi(tool.def.max_durability - h.def.max_durability)])
	rows.append(["Weight", CarryLoad.format_lb(tool.def.weight), CarryLoad.format_lb(h.def.weight), -_sgn(tool.def.weight, h.def.weight)])
	return { "against": h.def.display_name + " (in hand)", "rows": rows }


static func sources_of(base_id: StringName) -> Array:
	_index()
	var out: Array = []
	for t: String in _mined_from.get(base_id, []):
		out.append("Mined from %s" % t)
	for e: Dictionary in _made_by.get(base_id, []):
		out.append("%s at the %s (%s)" % [e.step.display_name, _station_name(e.step.station), e.recipe.display_name])
	return out


static func uses_of(base_id: StringName, item: ItemDef) -> Array:
	_index()
	var out: Array = []
	for stat: String in item.use_effects:
		out.append("Restores %s %s" % [str(item.use_effects[stat]), EFFECT_NAMES.get(stat, stat)])
	var seen := {}
	for e: Dictionary in _uses.get(base_id, []):
		var line := "%s (%s)" % [e.recipe.display_name, e.step.display_name]
		if not seen.has(line):
			seen[line] = true
			out.append(line)
	if item is ToolDef or _tool_for(item) != null:
		out.append("Taken in hand from the belt")
	return out


## Up to two miniature rows: how it is made, and the first thing it goes into.
static func diagram_of(base_id: StringName) -> Array:
	_index()
	var rows: Array = []
	var made: Array = _made_by.get(base_id, [])
	if not made.is_empty():
		rows.append(_step_row(made[0].step))
	var used: Array = _uses.get(base_id, [])
	if not used.is_empty():
		rows.append(_step_row(used[0].step))
	return rows


static func _step_row(step: CraftStepDef) -> Dictionary:
	var inputs: Array = []
	for id: StringName in step.inputs:
		var d := CraftItems.def(id)
		if d != null:
			inputs.append(d)
	return { "inputs": inputs, "output": CraftItems.def(step.output_item) }


static func _index() -> void:
	if _indexed:
		return
	_indexed = true
	for r: CraftRecipe in CraftCatalog.load_default().recipe_list():
		for step: CraftStepDef in r.steps:
			for id: StringName in step.inputs:
				if not _uses.has(id):
					_uses[id] = []
				_uses[id].append({ "recipe": r, "step": step })
			if step.output_item != &"":
				if not _made_by.has(step.output_item):
					_made_by[step.output_item] = []
				_made_by[step.output_item].append({ "recipe": r, "step": step })
	for t: TerrainDef in Defs.all_terrain():
		if t.drop_item != null:
			if not _mined_from.has(t.drop_item.id):
				_mined_from[t.drop_item.id] = []
			_mined_from[t.drop_item.id].append(t.display_name)


static func _station_name(id: StringName) -> String:
	var st: Variant = CraftCatalog.load_default().station_defs.get(id)
	return st.display_name.to_lower() if st != null else String(id).replace("_", " ")


static func _tool_for(item: ItemDef) -> ToolInstance:
	if item is ToolDef:
		return ToolInstance.new(item)
	return InventoryFeature._crafted_tool(item)


static func _sgn(a: float, b: float) -> int:
	return 0 if is_equal_approx(a, b) else (1 if a > b else -1)


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
