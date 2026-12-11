extends TestCase
## Minimal inventory (Assignment 001 section 13): configurable pack size, item quantities and the
## three weightless Shimmer slots.

const CONFIG := preload("res://data/config/inventory.tres")


## Any two different stackable items, so the tests don't depend on which ores exist.
func _items() -> Array:
	var out: Array = []
	for item: ItemDef in Defs.all_items():
		if item.category == ItemDef.Category.MATERIAL and item.max_stack > 1:
			out.append(item)
	out.sort_custom(func(a: ItemDef, b: ItemDef) -> bool: return String(a.id) < String(b.id))
	return out


func test_starting_pack_follows_the_config() -> void:
	var pack := Inventory.starting_pack()
	check_eq(pack.capacity, CONFIG.pack_slots, "pack slots come from data/config/inventory.tres")
	check(pack.shimmer != null, "the pack carries Shimmer slots")
	check_eq(pack.shimmer.capacity, 3, "the Shimmer starts with three slots")
	check_eq(CONFIG.shimmer_slots, 3, "three Shimmer slots configured")
	check(pack.shimmer.shimmer == null, "the Shimmer has no Shimmer of its own")


func test_quantities_and_totals() -> void:
	var items := _items()
	check(items.size() >= 2, "at least two materials defined")
	if items.size() < 2:
		return
	var a: ItemDef = items[0]
	var b: ItemDef = items[1]
	var pack := Inventory.starting_pack()
	pack.add(a, a.max_stack + 3)
	pack.add(b, 2)
	check_eq(pack.count(a), a.max_stack + 3, "quantity counted across stacks")
	check_eq(pack.used_slots(), 3, "two stacks of the first item, one of the second")
	var totals := pack.totals()
	check_eq(totals.size(), 2, "one total per item")
	check(totals[0].item == a and totals[0].qty == a.max_stack + 3, "first total adds its stacks")
	check(totals[1].item == b and totals[1].qty == 2, "second total")


func test_stacks_move_into_the_shimmer_and_back() -> void:
	var items := _items()
	if items.size() < 2:
		check(false, "at least two materials defined")
		return
	var a: ItemDef = items[0]
	var pack := Inventory.starting_pack()
	pack.add(a, 5)
	check_eq(pack.move_stack_to(pack.shimmer, 0), 5, "whole stack of five moved")
	check_eq(pack.used_slots(), 0, "pack slot freed")
	check_eq(pack.shimmer.used_slots(), 1, "Shimmer slot used")
	check_eq(pack.count(a), 5, "things in the Shimmer still count as carried")
	check_eq(pack.count_here(a), 0, "but are not in the pack itself")
	check_eq(pack.shimmer.move_stack_to(pack, 0), 5, "moved back")
	check_eq(pack.count_here(a), 5, "back in the pack")
	check_eq(pack.shimmer.used_slots(), 0, "Shimmer empty again")


func test_shimmer_holds_three_stacks_only() -> void:
	var items := _items()
	if items.size() < 2:
		check(false, "at least two materials defined")
		return
	var a: ItemDef = items[0]
	var pack := Inventory.starting_pack()
	for i in 4:
		pack.slots[i] = { "item": a, "qty": 20 }
	for i in 4:
		pack.move_stack_to(pack.shimmer, i)
	check_eq(pack.shimmer.used_slots(), 3, "three Shimmer slots filled")
	check_eq(pack.used_slots(), 1, "the fourth stack stays in the pack")
	check_eq(pack.count(a), 80, "nothing lost")


func test_shimmer_stack_limits_follow_the_inventory_design() -> void:
	var items := _items()
	if items.is_empty():
		check(false, "a material defined")
		return
	# The material with the biggest stack, so one pack slot holds the 50 moved below.
	var ore: ItemDef = items[0]
	for it: ItemDef in items:
		if it.max_stack > ore.max_stack:
			ore = it
	var pack := Inventory.starting_pack()
	check_eq(pack.shimmer.stack_limit(ore), mini(20, ore.max_stack), "raw materials stack to 20 in the Shimmer")
	check_eq(pack.stack_limit(ore), ore.max_stack, "the pack keeps the item's own stack size")
	var support := Defs.item(&"wooden_support")
	check_eq(pack.shimmer.stack_limit(support), 1, "large items take one Shimmer slot each")
	var pick := Defs.item(&"basic_pickaxe")
	check_eq(pack.shimmer.stack_limit(pick), 1, "tools take one Shimmer slot each")
	pack.add(ore, 50)
	var moved := pack.move_stack_to(pack.shimmer, 0)
	check_eq(moved, 50 if ore.max_stack < 50 else 50, "a big stack moves as far as the Shimmer allows")
	check_eq(pack.shimmer.count_here(ore), mini(50, 3 * mini(20, ore.max_stack)), "spread over the Shimmer slots, 20 a slot")
	check_eq(pack.count(ore), 50, "nothing lost")
	var p2 := Inventory.starting_pack()
	p2.add(support, 10)
	check_eq(p2.move_stack_to(p2.shimmer, 0), 3, "one support per Shimmer slot, so three move")
	check_eq(p2.shimmer.used_slots(), 3, "filling all three Shimmer slots")
	check_eq(p2.count_here(support), 7, "the rest stay in the pack")


func test_remove_uses_the_pack_first_then_the_shimmer() -> void:
	var items := _items()
	if items.size() < 2:
		check(false, "at least two materials defined")
		return
	var a: ItemDef = items[0]
	var pack := Inventory.starting_pack()
	pack.add(a, 4)
	pack.move_stack_to(pack.shimmer, 0)
	pack.add(a, 2)
	check(pack.remove(a, 3), "three removed from six carried")
	check_eq(pack.count_here(a), 0, "pack emptied first")
	check_eq(pack.shimmer.count_here(a), 3, "the rest came from the Shimmer")
	check(not pack.remove(a, 4), "cannot remove more than is carried")
	check_eq(pack.count(a), 3, "a refused removal takes nothing")


func test_capacity_can_change_without_losing_items() -> void:
	var items := _items()
	if items.size() < 2:
		check(false, "at least two materials defined")
		return
	var a: ItemDef = items[0]
	var b: ItemDef = items[1]
	var pack := Inventory.new(6)
	pack.add(a, 1)
	pack.slots[4] = { "item": b, "qty": 2 }
	check_eq(pack.set_capacity(20), 20, "pack grows")
	check_eq(pack.free_slots(), 18, "new slots are free")
	check_eq(pack.set_capacity(1), 2, "never shrinks below the slots in use")
	check_eq(pack.count(a), 1, "first item kept")
	check_eq(pack.count(b), 2, "second item kept")
	check_eq(pack.add(a, a.max_stack * 5), a.max_stack * 5 - (a.max_stack - 1), "a full pack refuses the rest")
