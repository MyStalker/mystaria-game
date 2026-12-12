class_name HubActions
## The test conveniences shared by the hub stations and the debug panel, so both do exactly the
## same thing. Each returns a short sentence for the HUD hint line.

## Ore emptied into the hub's bin: item id -> quantity. Lasts until the game is closed.
static var stockpile: Dictionary = {}


## Health, mana, food, water and the sprint reserve back to full.
static func restore_all(tree: SceneTree) -> String:
	var survival := tree.get_first_node_in_group(&"player_stats")
	if survival == null:
		return "Nothing to restore here"
	survival.stats.debug_restore(&"all")
	return "Health, mana, food and water restored"


## Placeholder provisions for trying hotbar item buttons: tops trail bread up to 3 and healing
## draughts up to 2 (pack + Shimmer). Returns "" when nothing was added.
static func give_provisions(context: WorldContext) -> String:
	var got := PackedStringArray()
	for pair in [[&"trail_bread", 3], [&"healing_draught", 2]]:
		if not Defs.has_item(pair[0]):
			continue
		var item := Defs.item(pair[0])
		var missing: int = pair[1] - context.inventory.count(item)
		if missing <= 0:
			continue
		var added := missing - context.inventory.add(item, missing)
		if added > 0:
			got.append("%d %s" % [added, item.display_name.to_lower()])
	return "" if got.is_empty() else "Took " + " and ".join(got)


## Every carried tool back to full durability.
static func repair_tools(context: WorldContext) -> String:
	for t in context.tools.tools + context.inventory.stowed_tools():
		Excavation.repair(t)
	return "Tools repaired"


## Adds up to `count` wooden supports to the pack.
static func give_supports(context: WorldContext, count: int) -> String:
	var item := Defs.item(&"wooden_support")
	var left := context.inventory.add(item, count)
	if left >= count:
		return "No room in the pack for supports"
	return "Took %d wooden supports (%d carried)" % [count - left, context.inventory.count(item)]


## Moves every material (ore) from the pack and the Shimmer into the hub's bin.
static func stash_materials(context: WorldContext) -> String:
	var moved := 0
	var packs: Array[Inventory] = [context.inventory]
	if context.inventory.shimmer != null:
		packs.append(context.inventory.shimmer)
	for pack in packs:
		for entry in pack.totals():
			var item: ItemDef = entry.item
			if item.category != ItemDef.Category.MATERIAL:
				continue
			pack.remove(item, pack.count_here(item))
			stockpile[item.id] = int(stockpile.get(item.id, 0)) + entry.qty
			moved += entry.qty
	if moved == 0:
		return "No ore to store. Bin: %s" % stockpile_text()
	return "Stored %d. Bin: %s" % [moved, stockpile_text()]


static func stockpile_total() -> int:
	var n := 0
	for id: StringName in stockpile:
		n += int(stockpile[id])
	return n


static func stockpile_text() -> String:
	if stockpile.is_empty():
		return "empty"
	var parts := PackedStringArray()
	for id: StringName in stockpile:
		var name := Defs.item(id).display_name if Defs.has_item(id) else String(id)
		parts.append("%d %s" % [stockpile[id], name.to_lower()])
	return ", ".join(parts)
