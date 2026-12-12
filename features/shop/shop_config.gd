class_name ShopConfig
extends Resource
## Every number the shop uses (COMMERCE_DESIGN.md, which supersedes the earlier prices in
## BLACKSMITHING_DESIGN.md section 13). Edit res://data/config/crafting/shop.tres;
## docs/SHOP_TUNING.md explains each setting.

@export_group("Silver")
## Silver Rascal starts the game with. Paid once, the first time the start area loads.
@export var starting_silver: float = 10.0

@export_group("Item values")
## Canon Quality I appraisal per price class (CraftItemDef.value_class), in silver. One silver
## is appraised like one Gem in the Codex price lists. Every slice hand tool is a light tool.
@export var class_values: Dictionary[StringName, float] = {
	&"light_tool": 80.0, &"heavy_tool": 100.0, &"anvil": 200.0,
}
## Appraisal multiplier by crafting grade. B is the canon price.
@export var grade_value_c: float = 0.5
@export var grade_value_b: float = 1.0
@export var grade_value_a: float = 1.5
@export var grade_value_s: float = 2.0

@export_group("Trading")
## Share of an item's appraisal the stall pays when Rascal sells to it.
@export var shop_buys_at: float = 0.5
## Share of an item's appraisal the stall charges when Rascal buys (items without a tariff).
@export var shop_sells_at: float = 1.0
## True: the stall also buys a tool that is not in the list below but has a price class (a tool
## design added later), at its class value.
@export var buys_any_priced_tool: bool = true

@export_group("Restocking")
## True: limited stock refills when Rascal comes home from a productive expedition.
@export var restock_after_expedition: bool = true
## An expedition is productive if Rascal picked up at least this many items during it (ore,
## coal...). Walking out and straight back in does not refill the stall. 0 = every trip counts.
@export var productive_expedition_items: int = 1

@export_group("Price list")
## One entry per item the stall sells or buys. See ShopEntry.
@export var entries: Array[ShopEntry] = []

@export_group("Stall")
## Name shown on the stall screen.
@export var stall_name: String = "Mel's stall"
## Map kinds that get a stall (the start area).
@export var stall_map_kinds: Array[StringName] = [&"sandbox", &"hub"]
## How close Rascal must stand to the stall to open it with E, in tiles.
@export var use_range_tiles: float = 1.5


func entry(item_id: StringName) -> ShopEntry:
	for e in entries:
		if e != null and e.item_id == item_id:
			return e
	return null


## Appraisal multiplier for a grade. Ungraded items (CraftGrade.NONE) are worth their value.
func grade_factor(grade: int) -> float:
	match grade:
		CraftGrade.C: return grade_value_c
		CraftGrade.B: return grade_value_b
		CraftGrade.A: return grade_value_a
		CraftGrade.S: return grade_value_s
	return 1.0


## The grades an entry is sold at: its sold_grades, or [NONE] for an ungraded item.
static func grades_sold(e: ShopEntry) -> Array[int]:
	var out: Array[int] = []
	if e.sold_grades.is_empty():
		out.append(CraftGrade.NONE)
	else:
		out.assign(e.sold_grades)
	return out
