class_name ShopState
extends RefCounted
## What the shop remembers between maps: stock left, whether the starting silver was paid, and
## whether the current expedition has been productive. One object lives for the whole game
## (ShopFeature.state()) and is ready to be saved.

signal changed

var config: ShopConfig
## "item_id|grade" -> units left, for entries with limited stock.
var stock_left: Dictionary = {}
var starting_silver_paid := false
## Items picked up since the current expedition started.
var items_this_expedition := 0


func _init(p_config: ShopConfig) -> void:
	config = p_config
	restock()


static func key(item_id: StringName, grade: int) -> String:
	return "%s|%d" % [item_id, grade]


## Refills every limited entry to its full stock.
func restock() -> void:
	stock_left.clear()
	for e in config.entries:
		if e != null and e.shop_sells and e.stock >= 0:
			for g in ShopConfig.grades_sold(e):
				stock_left[key(e.item_id, g)] = e.stock
	changed.emit()


## Units the stall has of an item at a grade: -1 if it never runs out, 0 if it does not sell it.
func stock_of(item_id: StringName, grade: int = CraftGrade.NONE) -> int:
	var e := config.entry(item_id)
	if e == null or not e.shop_sells or not ShopConfig.grades_sold(e).has(grade):
		return 0
	if e.stock < 0:
		return -1
	return stock_left.get(key(item_id, grade), 0)


func take_stock(item_id: StringName, grade: int, qty: int) -> void:
	var k := key(item_id, grade)
	if stock_left.has(k):
		stock_left[k] = maxi(0, stock_left[k] - qty)
		changed.emit()


# --- Expeditions (connected to Events by ShopFeature.state()) --------------------------------

func on_expedition_started(_kind: StringName, _seed: int) -> void:
	items_this_expedition = 0


func on_item_collected(_item_id: StringName, quantity: int, _position: Vector2) -> void:
	items_this_expedition += quantity


## Refills the stall after a productive expedition only (COMMERCE_DESIGN.md).
func on_expedition_ended(_kind: StringName) -> void:
	if config.restock_after_expedition and items_this_expedition >= config.productive_expedition_items:
		restock()
	items_this_expedition = 0


func connect_events() -> void:
	Events.expedition_started.connect(on_expedition_started)
	Events.item_collected.connect(on_item_collected)
	Events.expedition_ended.connect(on_expedition_ended)


func disconnect_events() -> void:
	for pair in [[Events.expedition_started, on_expedition_started],
			[Events.item_collected, on_item_collected], [Events.expedition_ended, on_expedition_ended]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


func to_dict() -> Dictionary:
	return {"stock_left": stock_left.duplicate(), "starting_silver_paid": starting_silver_paid,
		"items_this_expedition": items_this_expedition}


static func from_dict(p_config: ShopConfig, d: Dictionary) -> ShopState:
	var s := ShopState.new(p_config)
	for k in d.get("stock_left", {}):
		if s.stock_left.has(String(k)):
			s.stock_left[String(k)] = int(d.stock_left[k])
	s.starting_silver_paid = bool(d.get("starting_silver_paid", false))
	s.items_this_expedition = int(d.get("items_this_expedition", 0))
	return s
