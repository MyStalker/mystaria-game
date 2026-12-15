class_name HotbarItems
## Rules for item buttons on the hotbar: which items qualify, what using one does, and what it
## costs in combat.
##
## Retrieval: taking an item out costs one extra action in combat unless it is quick to reach.
## Quick access today is the Shimmer (Inventory.shimmer). The bandolier is not designed yet;
## it plugs in at quick_access() (ASSUMPTION, flagged in the PR: a second quick-access set
## next to the Shimmer).

## Items whose use is an existing combat action: item id -> action id.
const ITEM_ACTIONS := { &"rope": &"capture", &"wooden_support": &"interact" }
## Readable names for ItemDef.use_effects keys.
const EFFECT_NAMES := { "health": "health", "mana": "mana", "food": "food", "water": "water" }


## Whether an item can sit on the hotbar: consumables (potions, food, rope), placeables and lights
## (a lantern toggles its shutter, a torch goes to the off hand; HudHotbar.use_light).
static func is_usable(item: ItemDef) -> bool:
	return item != null and (item.category in [ItemDef.Category.CONSUMABLE, ItemDef.Category.PLACEABLE] \
			or item is LightItemDef)


## Carried anywhere (pack + Shimmer).
static func total(inv: Inventory, item: ItemDef) -> int:
	if inv == null or item == null:
		return 0
	var n := inv.count_here(item)
	if inv.shimmer != null:
		n += inv.shimmer.count_here(item)
	return n


## In the Shimmer or on the bandolier: free to take out in combat.
static func quick_access(inv: Inventory, item: ItemDef) -> bool:
	if inv == null or item == null:
		return false
	return inv.shimmer != null and inv.shimmer.count_here(item) > 0


## Extra actions to take it out in combat: 0 from quick access, else `pack_cost` (1).
static func retrieval_cost(inv: Inventory, item: ItemDef, pack_cost: int = 1) -> int:
	return 0 if quick_access(inv, item) else pack_cost


## Something happens when you use it (it has use_effects).
static func has_effect(item: ItemDef) -> bool:
	return item != null and not item.use_effects.is_empty()


## "Restores 35 food" style line, "" when the item has no effect of its own.
static func effect_text(item: ItemDef) -> String:
	if not has_effect(item):
		return ""
	var parts := PackedStringArray()
	for k in item.use_effects:
		parts.append("%d %s" % [int(item.use_effects[k]), EFFECT_NAMES.get(k, k)])
	return "Restores " + " and ".join(parts)


## Applies the item's effects to Rascal's stats. Returns what changed, readable.
static func apply_effects(stats: PlayerStats, item: ItemDef) -> String:
	if stats == null or not has_effect(item):
		return ""
	var parts := PackedStringArray()
	for k: String in item.use_effects:
		var amount := float(item.use_effects[k])
		var before := stats.get_value(StringName(k))
		if k == "health":
			stats.heal(amount)
		else:
			stats.debug_set(StringName(k), minf(before + amount, stats.get_max(StringName(k))))
		parts.append("+%d %s" % [roundi(stats.get_value(StringName(k)) - before), EFFECT_NAMES.get(k, k)])
	return ", ".join(parts)


## Removes one, from the Shimmer first when `shimmer_first` (combat: the free one), else from
## the pack first. Returns false when none is carried.
static func consume_one(inv: Inventory, item: ItemDef, shimmer_first: bool) -> bool:
	if total(inv, item) <= 0:
		return false
	var order: Array[Inventory] = [inv]
	if inv.shimmer != null:
		if shimmer_first:
			order.push_front(inv.shimmer)
		else:
			order.append(inv.shimmer)
	for c in order:
		if c.count_here(item) > 0:
			return c.remove(item, 1)
	return false


## Out of combat: eat / drink / use it. Returns the HUD message.
static func use_overworld(inv: Inventory, stats: PlayerStats, item: ItemDef) -> String:
	if total(inv, item) <= 0:
		return "No %s left" % item.display_name.to_lower()
	if ITEM_ACTIONS.get(item.id) == &"interact":
		return "Hold right mouse to put up a support"
	if ITEM_ACTIONS.get(item.id) == &"capture":
		return "Stand beside an incapacitated enemy and press E to capture her"
	if not has_effect(item):
		return "%s has no use here" % item.display_name
	if stats == null:
		return "Can't use that here"
	var changed := apply_effects(stats, item)
	consume_one(inv, item, false)
	return "%s: %s" % [item.display_name, changed]
