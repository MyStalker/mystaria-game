class_name HudPlacement
extends RefCounted
## Where the HUD's notifications may go (R4 toasts; Stalker, Dec 15: "the mining xp notification
## goes over the quest log, we need a flexible system that will check if anything is open and
## present it lower if need be").
##
## Panels that take screen space are OCCUPANTS: the HUD registers its own with occupy() (minimap,
## quest tracker, vitals, side panels, the dock and the controls line over it, the pack window,
## tutorial windows, the hotbar's menu, banner and Flow panel), and a panel built elsewhere joins
## the group GROUP (the combat HUD's initiative row, inspect panel, combat log and End Combat). An
## occupant counts while it is visible in the tree, with its rect as drawn now, so a panel that
## opens, closes, collapses or resizes, and a change of UI scale or window size, moves the
## notifications on the next frame with nothing to call.
##
## Notification STACKS (the XP feed, the top-centre alerts with the level-up notice, the hints and
## prompts above the dock) ask find_spot() every frame for a free place: they start at their
## preferred rect and slide along their main direction (the XP feed down, the bottom messages up)
## past whatever is open in the way; when that runs off the screen they may step aside past a
## panel (the XP feed: to its left), the nearest free place winning. With no free place at all they
## take the place that covers the least (big windows like the pack draw over the HUD's stacks).
##
## Everything is in the coordinates of `root`, the HUD's native 1080p UiScaleRoot.

const GROUP := &"hud_occupant"
## Room kept between a notification and the panel it slides past.
const GAP := UiTokens.HUD_PLACEMENT_GAP
## Places looked at before giving up (each is a rect test against every open panel).
const MAX_NODES := 64
## A step aside counts this many times a step along the slide.
const ASIDE_COST := 3.0

const DOWN := Vector2.DOWN
const UP := Vector2.UP
const LEFT := Vector2.LEFT
const RIGHT := Vector2.RIGHT

var root: Control
## Space kept clear at the screen edges (root units).
var edge := 0.0

## id -> Control or Callable (returns a Rect2 in root space; an empty rect means nothing).
var _occupants: Dictionary = {}


func _init(p_root: Control, p_edge: float = 0.0) -> void:
	root = p_root
	edge = p_edge


## Registers (or replaces) an occupant: a Control (counts while visible in the tree) or a Callable
## returning a Rect2 in root space.
func occupy(id: StringName, source: Variant) -> void:
	_occupants[id] = source


func release(id: StringName) -> void:
	_occupants.erase(id)


func has_occupant(id: StringName) -> bool:
	return _occupants.has(id)


## The screen area notifications may use (root space, inside the edge).
func area() -> Rect2:
	if root == null:
		return Rect2()
	return Rect2(Vector2.ZERO, root.size).grow(-edge)


## `c`'s rect in root space, or an empty rect while it isn't shown.
func rect_of(c: Control) -> Rect2:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree() or not c.is_visible_in_tree():
		return Rect2()
	if c.modulate.a <= 0.02 or c.size.x <= 0.0 or c.size.y <= 0.0:
		return Rect2()
	var xf := c.get_global_transform()
	if root != null:
		xf = root.get_global_transform().affine_inverse() * xf
	return xf * Rect2(Vector2.ZERO, c.size)


## Every open occupant now: [{ "id": StringName, "rect": Rect2 }]. `exclude` lists ids (or
## Controls) to leave out.
func occupied(exclude: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _occupants.keys():
		if exclude.has(id):
			continue
		var src: Variant = _occupants[id]
		var r := Rect2()
		if src is Callable:
			if not (src as Callable).is_valid():
				continue
			r = (src as Callable).call()
		elif typeof(src) == TYPE_OBJECT:
			if not is_instance_valid(src):
				_occupants.erase(id)  # the panel was freed
				continue
			if exclude.has(src):
				continue
			r = rect_of(src as Control)
		if r.has_area():
			out.append({ "id": id, "rect": r })
	if root != null and root.is_inside_tree():
		for n in root.get_tree().get_nodes_in_group(GROUP):
			var c := n as Control
			if c == null or exclude.has(c) or exclude.has(StringName(c.name)):
				continue
			var r := rect_of(c)
			if r.has_area():
				out.append({ "id": StringName(c.name), "rect": r })
	return out


## The ids of the occupants `rect` would cover now (tests, debugging).
func covered_by(rect: Rect2, exclude: Array = []) -> Array[StringName]:
	var out: Array[StringName] = []
	for o in occupied(exclude):
		if (o.rect as Rect2).intersects(rect):
			out.append(o.id)
	return out


## A free top-left position for a notification of `rect`'s size, as close to `rect` as it can be:
## it slides along `slide` past every open occupant in the way, and may step along `aside` past
## one (Vector2.ZERO: never aside); a step aside costs ASIDE_COST times a step along the slide, so
## "lower" wins over "beside" when both are free. With no free place on screen, the tried place
## that covers the least.
func find_spot(rect: Rect2, slide: Vector2, aside: Vector2 = Vector2.ZERO, exclude: Array = []) -> Vector2:
	var rects: Array[Rect2] = []
	for o in occupied(exclude):
		rects.append((o.rect as Rect2).grow(GAP))
	var bounds := area()
	var best := rect.position
	var best_cover := _cover(rect, rects)
	if best_cover <= 0.0:
		return best
	var dirs: Array[Vector2] = [slide]
	if aside != Vector2.ZERO:
		dirs.append(aside)
	# Best-first search over the places just past each occupant in the way.
	var open: Array[Vector2] = [rect.position]
	var seen := { rect.position.round(): true }
	var free := Vector2.INF
	var free_cost := INF
	var expanded := 0
	while not open.is_empty() and expanded < MAX_NODES:
		var pick := 0
		for i in range(1, open.size()):
			if _cost(open[i] - rect.position, slide, aside) < _cost(open[pick] - rect.position, slide, aside):
				pick = i
		var p: Vector2 = open.pop_at(pick)
		if _cost(p - rect.position, slide, aside) >= free_cost:
			break
		expanded += 1
		var r := Rect2(p, rect.size)
		for o in rects:
			if not o.intersects(r):
				continue
			for d in dirs:
				var q := _past(r, o, d)
				var key := q.round()
				if seen.has(key):
					continue
				seen[key] = true
				var qr := Rect2(q, rect.size)
				if not _inside(qr, bounds):
					continue
				var cover := _cover(qr, rects)
				var cost := _cost(q - rect.position, slide, aside)
				if cover <= 0.0:
					if cost < free_cost:
						free_cost = cost
						free = q
					continue
				if cover < best_cover:
					best_cover = cover
					best = q
				open.append(q)
	return free if free_cost < INF else best


## How far `d` is from the preferred place: along the slide, plus ASIDE_COST per step aside.
static func _cost(d: Vector2, slide: Vector2, aside: Vector2) -> float:
	var along := absf(d.dot(slide))
	var across := absf(d.dot(aside)) if aside != Vector2.ZERO else 0.0
	return along + ASIDE_COST * across


## Where `r` lands just past `o` moving along `dir` (one axis; the other stays).
static func _past(r: Rect2, o: Rect2, dir: Vector2) -> Vector2:
	var p := r.position
	if dir.y > 0.0:
		p.y = o.end.y
	elif dir.y < 0.0:
		p.y = o.position.y - r.size.y
	elif dir.x > 0.0:
		p.x = o.end.x
	elif dir.x < 0.0:
		p.x = o.position.x - r.size.x
	return p


static func _inside(r: Rect2, bounds: Rect2) -> bool:
	return r.position.x >= bounds.position.x - 0.5 and r.position.y >= bounds.position.y - 0.5 \
			and r.end.x <= bounds.end.x + 0.5 and r.end.y <= bounds.end.y + 0.5


## Total area of `r` covered by the occupants (overlaps counted once per occupant).
static func _cover(r: Rect2, rects: Array[Rect2]) -> float:
	var total := 0.0
	for o in rects:
		total += r.intersection(o).get_area()
	return total
