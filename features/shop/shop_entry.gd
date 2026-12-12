class_name ShopEntry
extends Resource
## One line of the shop's price list (COMMERCE_DESIGN.md, BLACKSMITHING_DESIGN.md section 13).
## Edit the entries in res://data/config/crafting/shop.tres; docs/SHOP_TUNING.md explains them.
##
## Prices come from the item's appraisal value:
##   what the stall pays    = value at the grade you bring × shop_buys_at (half)
##   what the stall charges = value at the grade it stocks × shop_sells_at (full),
##                            unless `tariff_price` is set (Harkness's tariffs on raw materials)
## For graded items the value is the grade B value, scaled by the grade factors in ShopConfig.

## The item (an id from res://data/items/). Entries for items that do not exist yet are kept
## but hidden.
@export var item_id: StringName
## Appraisal value in silver at grade B (or for an ungraded item). 0 = the canon rate for the
## item's price class (light tool 80, heavy tool 100, anvil 200; see ShopConfig).
@export var value: float = 0.0
## True if the stall sells this item.
@export var shop_sells: bool = false
## Fixed price the stall charges, instead of the value. 0 = no fixed price. Used for the
## tariff-inflated raw materials (iron ore 25, coal 10). Ungraded items only.
@export var tariff_price: float = 0.0
## For graded items: the grades the stall stocks (1 = C, 2 = B, 3 = A, 4 = S). Tools are sold
## up to A. Leave empty for ungraded items.
@export var sold_grades: Array[int] = []
## How many the stall has after each restock, per grade stocked. -1 = never runs out.
@export var stock: int = -1
## True if the stall buys this item from Rascal.
@export var shop_buys: bool = true
