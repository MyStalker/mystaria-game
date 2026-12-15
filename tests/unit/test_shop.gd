extends TestCase
## Shop rules (COMMERCE_DESIGN.md, which supersedes the earlier prices in BLACKSMITHING_DESIGN.md
## section 13): the price table, grade values, the half-value sale price, two-decimal silver, no
## repeat-sale drop, stock and restocking after productive expeditions, and the no-profit test
## for bought inputs.

const CONFIG := preload("res://data/config/crafting/shop.tres")
const TOOLS: Array[StringName] = [&"boughsteel_pickaxe", &"boughsteel_hammer",
	&"boughsteel_chisel", &"boughsteel_tongs", &"boughsteel_shovel"]
const RECIPE_DIR := "res://data/recipes/"

var _events: Array = []


## A copy of the shop config with the small stock levels the stock tests were written for
## (10 iron and coal, 1 tool of each grade). The real stall stocks 99 of everything.
static func _small_stock_config() -> ShopConfig:
	var c: ShopConfig = CONFIG.duplicate(true)
	for e in c.entries:
		if e != null and e.shop_sells:
			e.stock = 10 if e.item_id in [&"iron_ore", &"coal"] else (1 if not e.sold_grades.is_empty() else -1)
	return c


func _shop(silver: float = 0.0, config: ShopConfig = CONFIG, capacity: int = 12) -> Shop:
	var progress := CraftProgress.new()
	progress.silver = silver
	return Shop.new(config, ShopState.new(config), progress, Inventory.new(capacity))


func test_commerce_price_table() -> void:
	var shop := _shop()
	var NT := Shop.NOT_TRADED
	# item, the stall sells for, the stall buys for, stock (99 of everything sold, 0 not sold)
	var table := [
		[&"iron_ore", 25.0, 1.0, 99],
		[&"coal", 10.0, 1.0, 99],
		[&"trufula_root", NT, 2.0, 0],
		[&"adamantite_ore", NT, 10.0, 0],
		[&"wooden_handle", 4.0, NT, 99],
		[&"crucible", 10.0, NT, 99],
		[&"billet_mould", 6.0, NT, 99],
		[&"quenching_oil", 3.0, NT, 99],
	]
	for row in table:
		check_near(shop.sale_price(row[0]), row[1], 0.001, "%s: the stall sells for" % row[0])
		check_near(shop.purchase_price(row[0]), row[2], 0.001, "%s: the stall buys for" % row[0])
		check_eq(shop.state.stock_of(row[0]), row[3], "%s: stock" % row[0])
	check_near(shop.purchase_price(&"boughsteel_billet", CraftGrade.B), 5.0, 0.001, "B billet: buys for 5")
	check_eq(shop.sale_price(&"boughsteel_billet"), NT, "billets are not sold")


func test_tools_are_sold_through_grade_a() -> void:
	var shop := _shop()
	var sells := {CraftGrade.C: 40.0, CraftGrade.B: 80.0, CraftGrade.A: 120.0}
	for id in TOOLS:
		for g in sells:
			check_near(shop.sale_price(id, g), sells[g], 0.001, "%s %s sells for" % [id, CraftGrade.letter(g)])
			check_eq(shop.state.stock_of(id, g), 99, "%s %s: 99 in stock" % [id, CraftGrade.letter(g)])
		check_eq(shop.sale_price(id, CraftGrade.S), Shop.NOT_TRADED, "%s: S is not sold" % id)
		check_eq(shop.state.stock_of(id, CraftGrade.S), 0, "%s: no S stock" % id)
	var ids := shop.offers().filter(func(o: Dictionary) -> bool: return o.item_id == &"boughsteel_pickaxe")
	check_eq(ids.map(func(o: Dictionary) -> int: return o.grade), [CraftGrade.C, CraftGrade.B, CraftGrade.A],
		"the pickaxe is offered at C, B and A")


func test_grade_values_and_half_value_sale() -> void:
	var shop := _shop()
	var values := {CraftGrade.C: 40.0, CraftGrade.B: 80.0, CraftGrade.A: 120.0, CraftGrade.S: 160.0}
	var paid := {CraftGrade.C: 20.0, CraftGrade.B: 40.0, CraftGrade.A: 60.0, CraftGrade.S: 80.0}
	for g in values:
		check_near(shop.value(&"boughsteel_pickaxe", g), values[g], 0.001,
			"pickaxe appraisal at %s" % CraftGrade.letter(g))
		check_near(shop.purchase_price(&"boughsteel_pickaxe", g), paid[g], 0.001,
			"the stall pays half the appraisal at %s" % CraftGrade.letter(g))
	check_near(CONFIG.grade_factor(CraftGrade.C), 0.5, 0.001, "C is worth 50%")
	check_near(CONFIG.grade_factor(CraftGrade.B), 1.0, 0.001, "B is worth 100%")
	check_near(CONFIG.grade_factor(CraftGrade.A), 1.5, 0.001, "A is worth 150%")
	check_near(CONFIG.grade_factor(CraftGrade.S), 2.0, 0.001, "S is worth 200%")
	check_near(CONFIG.class_values[&"light_tool"], 80.0, 0.001, "light tool canon rate")
	check_near(CONFIG.class_values[&"heavy_tool"], 100.0, 0.001, "heavy tool canon rate")
	check_near(CONFIG.class_values[&"anvil"], 200.0, 0.001, "anvil canon rate")
	check_near(CONFIG.starting_silver, 10.0, 0.001, "starting silver")


func test_silver_has_two_decimal_places() -> void:
	var shop := _shop()
	check_near(shop.purchase_price(&"boughsteel_billet", CraftGrade.C), 2.5, 0.0001, "a C billet pays 2.50")
	check_near(shop.purchase_price(&"boughsteel_billet", CraftGrade.A), 7.5, 0.0001, "an A billet pays 7.50")
	CraftItems.add(shop.inventory, &"boughsteel_billet", 3, CraftGrade.C)
	var r := shop.sell(&"boughsteel_billet", CraftGrade.C, 3)
	check(r.ok, "three C billets sold")
	check_near(shop.progress.silver, 7.5, 0.0001, "for 7.50 silver")
	check_eq(Shop.format_silver(7.5), "7.50", "shown with two decimals")
	check_eq(Shop.format_silver(25.0), "25", "whole amounts shown plainly")
	shop.progress.silver = 0.1 + 0.2
	check_eq(shop.progress.silver, 0.3, "silver is kept to the hundredth")


func test_selling_pays_silver_with_no_repeat_drop() -> void:
	var shop := _shop()
	CraftItems.add(shop.inventory, &"boughsteel_pickaxe", 3, CraftGrade.S)
	CraftItems.add(shop.inventory, &"boughsteel_pickaxe", 1, CraftGrade.B)
	Events.shop_sold.connect(_on_event)
	for i in 3:
		var r := shop.sell(&"boughsteel_pickaxe", CraftGrade.S)
		check(r.ok, "S pickaxe %d sold" % (i + 1))
		check_near(r.silver, 80.0, 0.001, "S pickaxe %d still pays 80" % (i + 1))
	check_near(shop.progress.silver, 240.0, 0.001, "three S pickaxes")
	check_eq(CraftItems.count(shop.inventory, &"boughsteel_pickaxe", CraftGrade.S), 0, "all S sold")
	check_eq(CraftItems.count(shop.inventory, &"boughsteel_pickaxe", CraftGrade.B), 1, "the B is untouched")
	check(not shop.sell(&"boughsteel_pickaxe", CraftGrade.S).ok, "cannot sell what is not held")
	check_eq(_events.size(), 3, "every sale is announced")
	Events.shop_sold.disconnect(_on_event)


func test_selling_a_stack_and_unbought_items() -> void:
	var shop := _shop()
	CraftItems.add(shop.inventory, &"coal", 7)
	CraftItems.add(shop.inventory, &"wooden_handle", 2)
	var r := shop.sell(&"coal", CraftGrade.NONE, 7)
	check(r.ok and is_equal_approx(r.silver, 7.0), "seven coal for 7 silver")
	check(not shop.sell(&"wooden_handle").ok, "the stall does not buy handles back")
	check_eq(CraftItems.count(shop.inventory, &"wooden_handle"), 2, "handles kept")
	check(not shop.sell(&"coal", CraftGrade.NONE, 1).ok, "no coal left to sell")
	var goods := shop.sellables()
	check_eq(goods.size(), 1, "only the handles are left to list")
	check_eq(goods[0].price, Shop.NOT_TRADED, "and they are marked not bought")


func test_buying_costs_silver_and_stock() -> void:
	var shop := _shop(60.0, _small_stock_config())
	Events.shop_bought.connect(_on_event)
	var r := shop.buy(&"coal", 4)
	check(r.ok and is_equal_approx(r.silver, 40.0), "4 coal for 40 silver (tariff price)")
	check_near(shop.progress.silver, 20.0, 0.001, "silver paid")
	check_eq(CraftItems.count(shop.inventory, &"coal"), 4, "coal in the pack")
	check_eq(shop.state.stock_of(&"coal"), 6, "stock down to 6")
	r = shop.buy(&"iron_ore")
	check(not r.ok and r.reason.begins_with("Not enough silver"), "25 silver is too much with 20")
	check_near(shop.progress.silver, 20.0, 0.001, "nothing paid for a refused buy")
	shop.progress.silver = 500.0
	check(shop.buy(&"boughsteel_hammer", 1, CraftGrade.A).ok, "grade A hammer bought")
	check_near(shop.progress.silver, 380.0, 0.001, "for 120")
	check_eq(CraftItems.count(shop.inventory, &"boughsteel_hammer", CraftGrade.A), 1, "it is grade A")
	check(not shop.buy(&"boughsteel_hammer", 1, CraftGrade.A).ok, "only one A hammer in stock")
	check(shop.buy(&"boughsteel_hammer").ok, "the C hammer is a separate stock (and the default grade)")
	check_eq(CraftItems.count(shop.inventory, &"boughsteel_hammer", CraftGrade.C), 1, "C hammer held")
	check(not shop.buy(&"boughsteel_hammer", 1, CraftGrade.S).ok, "S tools are not sold")
	check(not shop.buy(&"coal", 7).ok, "cannot buy more than the stock")
	check(shop.buy(&"wooden_handle", 5).ok, "handles never run out")
	check_eq(shop.state.stock_of(&"wooden_handle"), -1, "still unlimited")
	check(not shop.buy(&"trufula_root").ok, "trufula root is not sold")
	check(not shop.buy(&"boughsteel_billet").ok, "billets are not sold")
	check_eq(_events.size(), 4, "every purchase is announced")
	Events.shop_bought.disconnect(_on_event)


func test_full_pack_refuses_and_changes_nothing() -> void:
	var shop := _shop(100.0, _small_stock_config(), 1)
	CraftItems.add(shop.inventory, &"coal", 48)
	var r := shop.buy(&"coal", 5)
	check(not r.ok and r.reason == "No room in your pack.", "five coal do not fit beside 48")
	check_eq(CraftItems.count(shop.inventory, &"coal"), 48, "no partial purchase left behind")
	check_near(shop.progress.silver, 100.0, 0.001, "nothing paid")
	check_eq(shop.state.stock_of(&"coal"), 10, "stock untouched")
	check(shop.buy(&"coal", 2).ok, "two do fit")


func test_restock_only_after_a_productive_expedition() -> void:
	ShopFeature.reset_persistent()
	var state := ShopFeature.state(_small_stock_config())
	var shop := Shop.new(state.config, state, CraftProgress.new(), Inventory.new())
	shop.progress.silver = 1000.0
	check(shop.buy(&"iron_ore", 10).ok and shop.buy(&"coal", 10).ok, "bought out the ore and coal")
	check(shop.buy(&"boughsteel_pickaxe", 1, CraftGrade.B).ok, "and the B pickaxe")
	check(not shop.buy(&"iron_ore").ok, "sold out stays sold out")
	# In and straight back out: a trivial transition, no refill.
	Events.expedition_started.emit(&"underground", 1)
	Events.expedition_ended.emit(&"underground")
	check_eq(state.stock_of(&"iron_ore"), 0, "an empty-handed trip does not refill")
	# A trip that brought something home refills everything.
	Events.expedition_started.emit(&"underground", 2)
	check_eq(state.stock_of(&"iron_ore"), 0, "starting an expedition does not refill")
	Events.item_collected.emit(&"iron_ore", 1, Vector2.ZERO)
	Events.expedition_ended.emit(&"underground")
	check_eq(state.stock_of(&"iron_ore"), 10, "iron refilled after a productive trip")
	check_eq(state.stock_of(&"coal"), 10, "coal refilled")
	check_eq(state.stock_of(&"boughsteel_pickaxe", CraftGrade.B), 1, "B pickaxe refilled")
	ShopFeature.reset_persistent()


## COMMERCE_DESIGN.md: every recipe must lose money even at S when all its inputs are bought
## and the result is sold to the stall. Oil and other consumables are left out, which makes the
## test stricter.
func test_no_profit_from_bought_inputs_even_at_s() -> void:
	var shop := _shop()
	var recipes: Array[CraftRecipe] = []
	for f in ResourceLoader.list_directory(RECIPE_DIR):
		var r := load(RECIPE_DIR + f) as CraftRecipe
		if r != null:
			recipes.append(r)
	check(recipes.size() >= 6, "recipes loaded")
	var checked := 0
	for r in recipes:
		var made := _recipe_output(r)
		var cost := _bought_cost(shop, r, recipes, 0) / float(made.qty)
		if cost == INF:
			continue
		var sold := shop.purchase_price(made.id, CraftGrade.S)
		if sold == Shop.NOT_TRADED:
			continue
		checked += 1
		check(sold < cost, "%s: S sells for %s, bought inputs cost %s" % [made.id,
			Shop.format_silver(sold), Shop.format_silver(cost)])
	check(checked >= 6, "every slice recipe was checked (%d)" % checked)


func test_starting_silver_is_paid_once() -> void:
	var shop := _shop()
	check(shop.grant_starting_silver(), "paid the first time")
	check_near(shop.progress.silver, 10.0, 0.001, "10 silver")
	check(not shop.grant_starting_silver(), "not paid again")
	check_near(shop.progress.silver, 10.0, 0.001, "still 10")


func test_items_not_in_the_game_yet_are_hidden() -> void:
	var shop := _shop()
	for o in shop.offers():
		check(CraftItems.exists(o.item_id), "%s exists" % o.item_id)
	var ids := shop.offers().map(func(o: Dictionary) -> StringName: return o.item_id)
	for id in [&"iron_ore", &"coal", &"wooden_handle", &"crucible", &"billet_mould", &"quenching_oil"]:
		check(ids.has(id), "%s offered" % id)
	for id in TOOLS:
		check(ids.has(id), "%s offered" % id)
	check(not ids.has(&"boughsteel_billet"), "billets not offered")


func test_config_changes_behaviour_without_code() -> void:
	var cfg: ShopConfig = CONFIG.duplicate(true)
	cfg.shop_buys_at = 0.75
	cfg.grade_value_s = 3.0
	cfg.class_values[&"light_tool"] = 100.0
	cfg.entry(&"iron_ore").tariff_price = 12.5
	cfg.entry(&"iron_ore").stock = 2
	cfg.entry(&"boughsteel_pickaxe").sold_grades = [CraftGrade.S]
	var shop := _shop(100.0, cfg)
	check_near(shop.purchase_price(&"boughsteel_pickaxe", CraftGrade.B), 75.0, 0.001, "buy share and class value")
	check_near(shop.purchase_price(&"boughsteel_pickaxe", CraftGrade.S), 225.0, 0.001, "grade factor")
	check_near(shop.sale_price(&"iron_ore"), 12.5, 0.001, "tariff price")
	check_eq(shop.state.stock_of(&"iron_ore"), 2, "ore stock")
	check_near(shop.sale_price(&"boughsteel_pickaxe", CraftGrade.S), 300.0, 0.001, "S pickaxes on sale")
	check_eq(shop.sale_price(&"boughsteel_pickaxe", CraftGrade.C), Shop.NOT_TRADED, "C no longer stocked")
	cfg.entry(&"iron_ore").shop_sells = false
	check(not shop.buy(&"iron_ore").ok, "an entry can stop being sold")
	cfg.productive_expedition_items = 0
	var state := ShopState.new(cfg)
	state.take_stock(&"coal", CraftGrade.NONE, 10)
	state.on_expedition_ended(&"underground")
	check_eq(state.stock_of(&"coal"), 99, "with 0, every trip refills")
	cfg.restock_after_expedition = false
	state.take_stock(&"coal", CraftGrade.NONE, 99)
	state.on_expedition_ended(&"underground")
	check_eq(state.stock_of(&"coal"), 0, "restocking can be switched off")


func test_progress_lookup_and_state_survive() -> void:
	ShopFeature.reset_persistent()
	CraftingFeature.reset_persistent()
	var p := ShopFeature.progress()
	check(p != null, "there is always a progress object")
	check(p == CraftingFeature.progress(), "it is the crafting progress")
	check(ShopFeature.state() == ShopFeature.state(), "one shop state per game")
	ShopFeature.state().take_stock(&"iron_ore", CraftGrade.NONE, 3)
	var restored := ShopState.from_dict(CONFIG, ShopFeature.state().to_dict())
	check_eq(restored.stock_of(&"iron_ore"), 96, "state round-trips")
	ShopFeature.reset_persistent()


# --- Helpers ----------------------------------------------------------------------------------

static func _recipe_output(r: CraftRecipe) -> Dictionary:
	for i in range(r.steps.size() - 1, -1, -1):
		if r.steps[i].output_item != &"":
			return {"id": r.steps[i].output_item, "qty": r.steps[i].output_quantity}
	return {"id": &"", "qty": 1}


## Silver to buy everything one run of `r` needs, making bought-in intermediates (billets) with
## their own recipe when the stall doesn't sell them. INF if some input can't be bought at all.
func _bought_cost(shop: Shop, r: CraftRecipe, recipes: Array[CraftRecipe], depth: int) -> float:
	if depth > 4:
		return INF
	var made_here := {}
	var total := 0.0
	for step in r.steps:
		for id: StringName in step.inputs:
			if made_here.has(id):
				continue
			var each := shop.sale_price(id)
			if each == Shop.NOT_TRADED:
				each = INF
				for other in recipes:
					var out := _recipe_output(other)
					if other != r and out.id == id:
						each = minf(each, _bought_cost(shop, other, recipes, depth + 1) / float(out.qty))
			total += each * step.inputs[id]
		if step.output_item != &"":
			made_here[step.output_item] = true
	return total


func _on_event(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null) -> void:
	_events.append([a, b, c, d])


func test_mel_sells_rope_for_captures() -> void:
	# Stalker, 2026-12-11: Mel's shop sells rope (restraints for the bounty captures).
	var shop := _shop(10.0)
	check(shop.offers().any(func(o: Dictionary) -> bool: return o.item_id == &"rope"), "rope on the stall")
	check_near(shop.sale_price(&"rope"), 2.0, 0.001, "rope costs 2 silver (provisional)")
	check_eq(shop.purchase_price(&"rope"), Shop.NOT_TRADED, "the stall does not buy rope back")
	check_eq(shop.state.stock_of(&"rope"), -1, "rope never runs out")
	check(shop.buy(&"rope", 3).ok, "bought three ropes")
	check_near(shop.progress.silver, 4.0, 0.001, "6 silver paid")
	check_eq(shop.inventory.count(Defs.item(&"rope")), 3, "the same rope item that Capture uses")


# --- The forge (bought, never crafted) -----------------------------------------------------------

func test_the_forge_is_bought_and_installed_not_crafted() -> void:
	var rules := CraftRules.load_default()
	var catalog := CraftCatalog.load_default()
	for r: CraftRecipe in catalog.recipe_list():
		check(r.output_item() != &"forge", "no recipe makes a forge (%s)" % r.id)
		for st in r.steps:
			check(st.output_item != &"forge", "no step makes a forge (%s)" % r.id)
	var workshop := CraftWorkshop.build_default(rules, catalog)
	check_eq(workshop.forge_grade(rules), CraftGrade.A, "the workshop starts with the A forge (today's tuning)")
	var config: ShopConfig = load("res://data/config/crafting/shop.tres")
	var progress := CraftProgress.new()
	progress.silver = 10000.0
	var pack := Inventory.new(10)
	var shop := Shop.new(config, ShopState.new(config), progress, pack, workshop)
	var offered: Array[int] = []
	for o in shop.offers():
		if o.item_id == &"forge":
			offered.append(o.grade)
	check_eq(offered, [CraftGrade.S] as Array[int], "only forges better than the one installed are offered")
	var worse := shop.buy(&"forge", 1, CraftGrade.B)
	check(not worse.ok, "a worse forge cannot be bought over a better one")
	var r := shop.buy(&"forge", 1, CraftGrade.S)
	check(r.ok and r.get("installed", false), "buying the S forge installs it")
	check_near(r.silver, 600.0, 0.001, "the S forge costs 600 silver")
	check_eq(CraftItems.count(pack, &"forge", CraftGrade.S), 0, "it does not go into the pack")
	check_eq(workshop.forge_grade(rules), CraftGrade.S, "every station now runs on the S forge")
	for st: CraftStation in workshop.stations.values():
		check_eq(st.tier_id, &"s", "%s is on the S tier" % st.def.id)
	var none := Shop.new(config, ShopState.new(config), progress, pack)
	for o in none.offers():
		check(o.item_id != &"forge", "a shop with no workshop offers no forge")
