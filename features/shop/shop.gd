class_name Shop
extends RefCounted
## The shop's rules: prices, buying and selling (COMMERCE_DESIGN.md; BLACKSMITHING_DESIGN.md
## section 13). Plain logic with no nodes, so tests and the stall screen use the same code.
##
##     var shop := Shop.new(config, state, progress, inventory)
##     shop.sale_price(&"iron_ore")                                # what the stall charges: 25
##     shop.purchase_price(&"boughsteel_pickaxe", CraftGrade.B)    # what the stall pays: 40
##     shop.buy(&"coal", 3)                                        # {ok, reason, silver}
##     shop.buy(&"boughsteel_pickaxe", 1, CraftGrade.A)
##     shop.sell(&"boughsteel_pickaxe", CraftGrade.S)
##
## Silver has two decimal places and lives on the shared CraftProgress. Items go to and come
## from Rascal's carried inventory. No price drop for repeated sales [Approved 2026-12-11].

signal changed

const NOT_TRADED := -1.0
const CENT := 0.01

var config: ShopConfig
var state: ShopState
var progress: CraftProgress
var inventory: Inventory
## The workshop a bought forge is installed in (null: forges are not offered).
var workshop: CraftWorkshop
var rules: CraftRules


func _init(p_config: ShopConfig, p_state: ShopState, p_progress: CraftProgress, p_inventory: Inventory, p_workshop: CraftWorkshop = null) -> void:
	config = p_config
	state = p_state
	progress = p_progress
	inventory = p_inventory
	workshop = p_workshop
	rules = CraftRules.load_default()


## True for an item that is installed in the workshop when bought (the forge).
static func installs_forge(item_id: StringName) -> bool:
	var d := CraftItems.def(item_id)
	return d is CraftItemDef and d.installs_forge


## "25" for whole amounts, "2.50" otherwise.
static func format_silver(amount: float) -> String:
	var a := snappedf(amount, CENT)
	return str(int(a)) if is_equal_approx(a, roundf(a)) else "%.2f" % a


## Pays the starting silver the first time the game reaches a shop. Returns true if it paid.
func grant_starting_silver() -> bool:
	if state.starting_silver_paid:
		return false
	state.starting_silver_paid = true
	progress.silver += config.starting_silver
	changed.emit()
	return true


# --- Prices -----------------------------------------------------------------------------------

## The item's appraisal in silver at a grade (before the stall's share). 0 if it has none.
func value(item_id: StringName, grade: int = CraftGrade.NONE) -> float:
	var base := 0.0
	var e := config.entry(item_id)
	if e != null and e.value > 0.0:
		base = e.value
	else:
		var d := CraftItems.def(item_id)
		if d is CraftItemDef and d.value_class != &"":
			base = config.class_values.get(d.value_class, 0.0)
	return base * config.grade_factor(grade)


## What the stall charges for one unit at `grade`, or NOT_TRADED if it does not sell it.
## With no grade given, the first grade it stocks.
func sale_price(item_id: StringName, grade: int = CraftGrade.NONE) -> float:
	var e := config.entry(item_id)
	if e == null or not e.shop_sells:
		return NOT_TRADED
	var grades := ShopConfig.grades_sold(e)
	if grade == CraftGrade.NONE:
		grade = grades[0]
	if not grades.has(grade):
		return NOT_TRADED
	if e.tariff_price > 0.0 and grade == CraftGrade.NONE:
		return snappedf(e.tariff_price, CENT)
	var v := value(item_id, grade)
	return maxf(CENT, snappedf(v * config.shop_sells_at, CENT)) if v > 0.0 else NOT_TRADED


## What the stall pays for one unit at `grade`, or NOT_TRADED if it does not buy it.
func purchase_price(item_id: StringName, grade: int = CraftGrade.NONE) -> float:
	var e := config.entry(item_id)
	if e != null and not e.shop_buys:
		return NOT_TRADED
	if e == null and not config.buys_any_priced_tool:
		return NOT_TRADED
	if CraftItems.is_graded(item_id) and grade < CraftGrade.C:
		return NOT_TRADED
	var v := value(item_id, grade)
	return maxf(CENT, snappedf(v * config.shop_buys_at, CENT)) if v > 0.0 else NOT_TRADED


# --- The two lists on the stall screen --------------------------------------------------------

## What the stall offers, one row per item and grade, in price-list order:
## [{item_id, grade, label, price, stock, item}]. stock is -1 for "never runs out". Items that
## do not exist in the game yet are left out.
func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in config.entries:
		if e == null or not e.shop_sells or not CraftItems.exists(e.item_id):
			continue
		var forge := installs_forge(e.item_id)
		if forge and workshop == null:
			continue
		for g in ShopConfig.grades_sold(e):
			# Only forges better than the one in the workshop are offered.
			if forge and g <= workshop.forge_grade(rules):
				continue
			var price := sale_price(e.item_id, g)
			if price == NOT_TRADED:
				continue
			out.append({"item_id": e.item_id, "grade": g, "price": price,
				"stock": state.stock_of(e.item_id, g), "label": CraftItems.label(e.item_id, g),
				"item": CraftItems.variant(e.item_id, g)})
	return out


## What Rascal carries, merged by item and grade: [{item_id, grade, label, qty, price, item}].
## price is NOT_TRADED for things the stall will not buy.
func sellables() -> Array[Dictionary]:
	var merged := {}
	var order: Array = []
	for s in CraftItems.all_stacks(inventory):
		var key := ShopState.key(s.id, s.grade)
		if merged.has(key):
			merged[key].qty += s.qty
			continue
		order.append(key)
		merged[key] = {"item_id": s.id, "grade": s.grade, "qty": s.qty, "item": s.item,
			"label": s.item.display_name, "price": purchase_price(s.id, s.grade)}
	var out: Array[Dictionary] = []
	for key in order:
		out.append(merged[key])
	return out


# --- Trading ----------------------------------------------------------------------------------

## Buys `qty` from the stall at `grade` (NONE: the first grade it stocks). Returns
## {ok, reason, silver} where silver is what was paid and reason is one plain sentence when it
## fails. All or nothing.
func buy(item_id: StringName, qty: int = 1, grade: int = CraftGrade.NONE) -> Dictionary:
	var e := config.entry(item_id)
	if e != null and e.shop_sells and grade == CraftGrade.NONE:
		grade = ShopConfig.grades_sold(e)[0]
	var price := sale_price(item_id, grade)
	if price == NOT_TRADED or not CraftItems.exists(item_id) or qty <= 0:
		return _fail("The stall doesn't sell that.")
	var stock := state.stock_of(item_id, grade)
	if stock >= 0 and stock < qty:
		return _fail("Sold out until you come back from a productive expedition." if stock == 0
			else "Only %d left." % stock)
	var cost := snappedf(price * qty, CENT)
	if progress.silver + CENT * 0.5 < cost:
		return _fail("Not enough silver: %s needed, you have %s." % [format_silver(cost), format_silver(progress.silver)])
	if installs_forge(item_id):
		return _buy_forge(item_id, grade, cost)
	var left := CraftItems.add(inventory, item_id, qty, grade)
	if left > 0:
		if qty - left > 0:
			CraftItems.remove(inventory, item_id, qty - left, grade)
		return _fail("No room in your pack.")
	progress.silver -= cost
	state.take_stock(item_id, grade, qty)
	Events.shop_bought.emit(item_id, grade, qty, cost)
	changed.emit()
	return {"ok": true, "reason": "", "silver": cost}


## Sells `qty` of an item at exactly `grade` (NONE for ungraded items). Returns
## {ok, reason, silver} where silver is what Rascal was paid. All or nothing.
func sell(item_id: StringName, grade: int = CraftGrade.NONE, qty: int = 1) -> Dictionary:
	var price := purchase_price(item_id, grade)
	if price == NOT_TRADED or qty <= 0:
		return _fail("The stall doesn't buy that.")
	if CraftItems.count(inventory, item_id, grade) < qty:
		return _fail("You don't have that many.")
	CraftItems.remove(inventory, item_id, qty, grade)
	var earned := snappedf(price * qty, CENT)
	progress.silver += earned
	Events.shop_sold.emit(item_id, grade, qty, earned)
	changed.emit()
	return {"ok": true, "reason": "", "silver": earned}


## A forge is not carried: it replaces the workshop's forge at once.
func _buy_forge(item_id: StringName, grade: int, cost: float) -> Dictionary:
	if workshop == null:
		return _fail("The stall doesn't sell that.")
	if grade <= workshop.forge_grade(rules):
		return _fail("Your workshop already has a forge at least this good.")
	if not workshop.install_forge(rules, grade):
		return _fail("The stall doesn't sell that.")
	progress.silver -= cost
	state.take_stock(item_id, grade, 1)
	Events.shop_bought.emit(item_id, grade, 1, cost)
	changed.emit()
	return {"ok": true, "reason": "", "silver": cost, "installed": true}


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "silver": 0.0}
