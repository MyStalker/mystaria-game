extends Node2D
## Items lying on the floor, for now only ore that did not fit in a full inventory. Rascal picks a
## pile up by walking over it, as soon as there is room (partly, if only some fits). Piles belong
## to the current map and vanish with it. Lives under TerrainView: drawn on the floor, below
## Rascal and any visibility overlay.

## How close Rascal's centre must come to a pile to pick it up (pixels).
const PICKUP_RADIUS := 14.0

## Array of { "id": int, "item": ItemDef, "qty": int, "pos": Vector2, "t": float }.
var piles: Array = []
## Called with (text, world_pos) when something is picked up or refused; set by MiningFeature.
var on_feedback: Callable

var _full_warned: Dictionary = {}  # pile id -> true while Rascal stands on it with a full inventory
var _next_id := 0


## Drops `qty` of `item` near `at` (scattered a little so several piles stay readable).
func drop(item: ItemDef, qty: int, at: Vector2) -> void:
	if item == null or qty <= 0:
		return
	var jitter := Vector2(randf_range(-6, 6), randf_range(-4, 6))
	_next_id += 1
	piles.append({ "id": _next_id, "item": item, "qty": qty, "pos": at + jitter, "t": randf() * TAU })
	queue_redraw()


func total(item: ItemDef) -> int:
	var n := 0
	for p in piles:
		if p.item == item:
			n += p.qty
	return n


## Moves piles within reach of `position` into `inventory`. Returns units picked up.
func collect_near(position: Vector2, inventory: Inventory) -> int:
	var picked := 0
	for p in piles.duplicate():
		if p.pos.distance_to(position) > PICKUP_RADIUS:
			_full_warned.erase(p.id)
			continue
		var leftover := inventory.collect(p.item, p.qty)
		var taken: int = p.qty - leftover
		if taken > 0:
			picked += taken
			p.qty = leftover
			Events.item_collected.emit(p.item.id, taken, p.pos)
			if on_feedback.is_valid():
				on_feedback.call("+%d %s" % [taken, p.item.display_name], p.pos)
		elif not _full_warned.has(p.id):
			_full_warned[p.id] = true
			if on_feedback.is_valid():
				on_feedback.call("Too heavy to carry" if inventory.too_heavy_to_collect(p.item) else "Inventory full", p.pos)
		if p.qty <= 0:
			piles.erase(p)
			_full_warned.erase(p.id)
	if picked > 0:
		queue_redraw()
	return picked


func _process(delta: float) -> void:
	if piles.is_empty():
		return
	for p in piles:
		p.t += delta * 3.0
	queue_redraw()


func _draw() -> void:
	for p in piles:
		var base: Vector2 = p.pos
		var lift := Vector2(0, -1.5 - sin(p.t) * 1.5)
		var color: Color = p.item.placeholder_color
		draw_set_transform(base + Vector2(0, 3), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO)
		var pts := PackedVector2Array([Vector2(-5, 1), Vector2(-3, -4), Vector2(2, -5), Vector2(5, -1), Vector2(3, 3), Vector2(-2, 3)])
		for i in pts.size():
			pts[i] += base + lift
		draw_colored_polygon(pts, color)
		draw_polyline(pts + PackedVector2Array([pts[0]]), color.darkened(0.5), 1.0)
		draw_circle(base + lift + Vector2(-1, -2), 1.2, color.lightened(0.6))
		if p.qty > 1:
			draw_string(ThemeDB.fallback_font, base + Vector2(5, 6), str(p.qty), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
