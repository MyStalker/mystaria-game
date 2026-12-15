class_name InventoryFeature
extends Node
## Carrying weight in play (INVENTORY_DESIGN.md encumbrance prototype). Every physics frame it
## reads WorldContext.carry_load and applies the tier:
##   comfortable  no penalty
##   burdened     sprinting costs more of the reserve (PlayerStats.sprint_cost_scale)
##   overloaded   slower, no sprint (Rascal.speed_multiplier, Rascal.sprint_blocked_by_load)
##   straining    very slow, no sprint
##   too heavy    as straining, and voluntary collection stops (Inventory.collect_weight_limit)
## Thresholds and penalties are tunables in data/config/inventory.tres.
##
## Also the shared rules for equipping and stowing tools (used by the pack window's right-click
## and drag and drop): see equip_from_slot() and stow_belt_tool().

var context: WorldContext
var tier: CarryLoad.Tier = CarryLoad.Tier.COMFORTABLE


func _init() -> void:
	# Decide speed and sprint before Rascal (priority 0) moves this frame.
	process_physics_priority = -9


func setup(ctx: WorldContext) -> void:
	name = "Inventory"
	context = ctx
	apply()


func _physics_process(_delta: float) -> void:
	apply()


## Applies the current load to Rascal, his stats and the pack. Returns the tier.
func apply() -> CarryLoad.Tier:
	if context == null or context.carry_load == null:
		return tier
	var load := context.carry_load
	tier = load.tier()
	if context.rascal != null:
		context.rascal.speed_multiplier = load.speed_multiplier(tier)
		context.rascal.sprint_blocked_by_load = not load.sprint_allowed(tier)
	var stats: Node = get_tree().get_first_node_in_group(&"player_stats") if is_inside_tree() else null
	if stats != null and stats.get("stats") != null:
		stats.stats.sprint_cost_scale = load.sprint_cost_multiplier(tier)
	context.inventory.collect_weight_limit = load.collect_limit_for_pack()
	return tier


# --- Equipping and stowing (shared by right-click and drag and drop) ---------------------------

## Why equipping or stowing is refused right now ("" when allowed): tools stay put in combat.
static func equip_blocked_reason(tree: SceneTree) -> String:
	var combat: Node = tree.get_first_node_in_group(&"combat") if tree != null else null
	if combat != null and combat.get("in_combat") == true:
		return "You can't change tools in the middle of combat"
	return ""


## Whether the stack in `inv` slot `index` can be taken in hand (a stowed tool, a tool item, or a
## crafted pickaxe).
static func is_equippable(inv: Inventory, index: int) -> bool:
	if inv == null or index < 0 or index >= inv.capacity or inv.slots[index] == null:
		return false
	var slot: Dictionary = inv.slots[index]
	if slot.has("tool"):
		return true
	if slot.item is ToolDef:
		return true
	return _crafted_tool(slot.item) != null


## Takes the tool in `inv` slot `index` onto the belt and into Rascal's hands (inserted at
## `belt_index`, the end when -1). Returns "" on success or the reason it failed.
static func equip_from_slot(inv: Inventory, index: int, belt: ToolBelt, belt_index: int = -1) -> String:
	if not is_equippable(inv, index):
		return "That can't be held"
	var slot: Dictionary = inv.slots[index]
	var tool: ToolInstance
	if slot.has("tool"):
		tool = inv.take_tool(index)
	else:
		tool = ToolInstance.new(slot.item) if slot.item is ToolDef else _crafted_tool(slot.item)
		if tool == null:
			return "That can't be held"
		if slot.qty <= 1:
			inv.slots[index] = null
		else:
			slot.qty -= 1
		inv.changed.emit()
	belt.insert(tool, belt_index, true)
	return ""


## Puts belt tool `belt_index` into `inv` (slot `at` when free, else the first free slot).
## Returns "" on success or the reason it failed.
static func stow_belt_tool(belt: ToolBelt, belt_index: int, inv: Inventory, at: int = -1) -> String:
	if belt_index < 0 or belt_index >= belt.tools.size():
		return "No tool there"
	if inv.free_slots() <= 0 or (at >= 0 and at < inv.capacity and inv.slots[at] != null and inv.slots.find(null) < 0):
		return "No room in the pack"
	var tool := belt.tools[belt_index]
	if inv.stow_tool(tool, at) < 0:
		return "No room in the pack"
	belt.remove_at(belt_index)
	return ""


## A usable tool for a crafted, graded item (a Boughsteel pickaxe), or null.
static func _crafted_tool(item: ItemDef) -> ToolInstance:
	var base := CraftItems.base_of(item)
	if not (base is CraftItemDef):
		return null
	return CraftTools.make_tool_instance(CraftRules.load_default(), base.id, CraftItems.grade_of(item))


## Grade letter of a slot's stack (&"" when ungraded): crafted variants and crafted tools.
static func grade_letter(slot: Variant) -> StringName:
	if slot == null:
		return &""
	var g: int = CraftTools.grade_of_tool(slot.tool) if slot.has("tool") else CraftItems.grade_of(slot.item)
	return StringName(CraftGrade.letter(g)) if g >= CraftGrade.F else &""
