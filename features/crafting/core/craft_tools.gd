class_name CraftTools
## Turns a crafted, graded tool item into a tool Rascal can use. A crafted pickaxe becomes an
## ordinary ToolInstance whose stats come from its grade (tools.tres), so mining needs no new
## rules to feel a better pickaxe.

const META_GRADE := &"craft_grade"


## A usable tool for a crafted item at a grade (null if the item is not a mining tool).
static func make_tool_instance(rules: CraftRules, item_id: StringName, grade: int) -> ToolInstance:
	var base := CraftItems.def(item_id)
	if not (base is CraftItemDef) or base.tool_design != &"pickaxe":
		return null
	var def := ToolDef.new()
	def.id = base.id
	def.display_name = CraftItems.label(item_id, grade)
	def.category = ItemDef.Category.TOOL
	def.max_stack = 1
	def.weight = base.weight
	def.placeholder_color = base.placeholder_color
	def.icon = base.icon
	def.description = base.description
	def.tool_type = ToolDef.ToolType.PICKAXE
	def.mining_power = rules.tools.pickaxe_power(grade)
	def.max_durability = rules.tools.pickaxe_durability(grade)
	def.swing_interval = rules.tools.pickaxe_swing_interval
	def.reach_tiles = rules.tools.pickaxe_reach_tiles
	var tool := ToolInstance.new(def)
	tool.set_meta(META_GRADE, grade)
	return tool


## The crafting grade of a tool on the belt (NONE for tools that were not crafted).
static func grade_of_tool(tool: ToolInstance) -> int:
	return tool.get_meta(META_GRADE, CraftGrade.NONE) if tool != null else CraftGrade.NONE


## Moves a crafted pickaxe of `grade` from the inventory onto the belt, in place of the pickaxe
## carried now (which is put away: the old one is not returned to the inventory unless it was
## crafted). Returns false if Rascal holds no such pickaxe.
static func equip_pickaxe(rules: CraftRules, inventory: Inventory, belt: ToolBelt, grade: int, item_id: StringName = &"boughsteel_pickaxe") -> bool:
	if CraftItems.count(inventory, item_id, grade) < 1:
		return false
	var tool := make_tool_instance(rules, item_id, grade)
	if tool == null:
		return false
	CraftItems.remove(inventory, item_id, 1, grade)
	for i in belt.tools.size():
		if belt.tools[i].def.tool_type == ToolDef.ToolType.PICKAXE:
			var old := belt.tools[i]
			var old_grade := grade_of_tool(old)
			if old_grade != CraftGrade.NONE and old.durability >= old.def.max_durability:
				CraftItems.add(inventory, old.def.id, 1, old_grade)
			belt.tools[i] = tool
			if i == belt.selected_index:
				belt.selected_changed.emit(tool)
			return true
	belt.add(tool)
	return true
