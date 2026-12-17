class_name AlloyingShovel
extends SmeltingShovel
## Alloying's shovel (Stalker, Dec 15 R4: "For dragging on alloy, make it instead so it works off a
## shovel visibly filling up. Use the same shovels and controls as for smelt."). It IS smelting's
## shovel: the same blade, grip, tilt limits, tip-out and grade sizes from the same settings
## (AlloyingConfig.shovel_config, smelting.tres), facing left like it. What differs is the world
## the grains fall into, so this class only replaces where the blade may go (move_to) and where
## falling grains land (_land_falling): the bench of the alloying minigame, in bench units (x right,
## y down, the mixing bin's rim at y 0, the bin from x 0 to bin_width).
##
## A grain (a Piece) is `cells_per_grain` cells of one ingredient (Piece.kind, its index in the
## mix; Piece.fuel holds its cells). Landing:
##   cup      it fell in through a cup's rim: into that cup
##   scale    it hit a cup's side or its scale: it bounces back to its supply (spilled)
##   bin      it fell into the mixing bin past the cups (unmeasured)
##   supply   it fell back into a supply tub
##   floor    anywhere else: back to its supply (spilled)
## The minigame collects `landed` after each step.

## Supply tubs (index = ingredient), cups (index = cup) and the mixing bin, in bench units. Set by
## the minigame from AlloyingConfig.
var supplies: Array[Rect2] = []
var cups: Array[Rect2] = []
var bin := Rect2(0, 0, 110, 50)
## How far each scale's platform reaches out past its cup.
var scale_overhang: float = 6.0
## Where the blade may go: the bench's bounds.
var bounds := Rect2(-125, -150, 260, 210)
## Height of the powder in the mixing bin at x (bench units, y down), so the blade stays clear of it.
var bin_top: Callable
var bin_clearance: float = 8.0

## Grains that landed since the minigame last collected them: {"piece", "where", "index"}.
var landed: Array[Dictionary] = []


func _init(p_cfg: SmeltingConfig, seed: int) -> void:
	super(p_cfg, seed)


## Puts the blade at `p` straight away (the start of the step: it lies over the first supply).
func place(p: Vector2) -> void:
	move_to(p)
	pos = target
	vel = Vector2.ZERO
	_prev_pos = pos


## The supply the blade is in (scooping reaches it), or -1.
func supply_under() -> int:
	for k in supplies.size():
		if supplies[k].grow(blade_length * 0.25).has_point(pos):
			return k
	return -1


func in_pile() -> bool:
	return supply_under() >= 0


## Cells of powder on the blade.
func load_cells() -> float:
	return load_fuel()


## The ingredient on the blade, or -1 when it is empty.
func load_kind() -> int:
	for p in pieces:
		if p.on_blade:
			return p.kind
	return -1


## Where a tip-out now would pour: the first thing under the pour point, {"where", "index"}:
## &"cup" (index the cup), &"bin", &"supply" (index the tub) or &"floor".
func pour_target() -> Dictionary:
	var x := pour_x()
	var y := tip().y
	for c in cups.size():
		var r := cups[c]
		if x >= r.position.x and x <= r.end.x and y < r.position.y:
			return {"where": &"cup", "index": c}
	if x >= bin.position.x and x <= bin.end.x:
		return {"where": &"bin", "index": -1}
	for k in supplies.size():
		if x >= supplies[k].position.x and x <= supplies[k].end.x:
			return {"where": &"supply", "index": k}
	return {"where": &"floor", "index": -1}


## Where the player holds the shovel (the mouse, in bench units). It stays on the bench, never
## dips into the mixing bin (it hovers clear of the powder there) and goes down into a supply tub
## only part-way, into the heap.
func move_to(p: Vector2) -> void:
	var x := clampf(p.x, bounds.position.x + half_length(), bounds.end.x - half_length())
	var y := clampf(p.y, bounds.position.y, bounds.end.y)
	var lo := y
	# Over the bin (any part of the blade over it): clear of the powder.
	var a := x - half_length()
	var b := x + half_length()
	if b > bin.position.x and a < bin.end.x:
		var top := bin.position.y
		if bin_top.is_valid():
			for sx in [a, x, b]:
				top = minf(top, float(bin_top.call(clampf(sx, bin.position.x, bin.end.x))))
		lo = minf(lo, top - bin_clearance)
	# Over a supply: down into its heap, no deeper than half the tub.
	for r in supplies:
		if x >= r.position.x - half_length() * 0.5 and x <= r.end.x + half_length() * 0.5:
			lo = minf(lo, r.position.y + r.size.y * 0.5)
	target = Vector2(x, minf(y, lo))


func _land_falling() -> void:
	for i in range(pieces.size() - 1, -1, -1):
		var p := pieces[i]
		if p.on_blade or _left_now.has(p):
			continue   # (one that left the blade this step starts falling next step)
		var hit := _hit(p)
		if hit.is_empty():
			continue
		hit["piece"] = p
		landed.append(hit)
		pieces.remove_at(i)


## What a falling grain has hit this step, or {} while it is still in the air.
func _hit(p: Piece) -> Dictionary:
	for c in cups.size():
		var r := cups[c]
		# In through the rim.
		if p.prev.y < r.position.y and p.pos.y >= r.position.y and p.pos.x >= r.position.x and p.pos.x <= r.end.x:
			return {"where": &"cup", "index": c}
		if r.has_point(p.pos):
			# Inside: it came over the rim or off a blade dipped into the cup (into the cup), or in
			# through the side (off its wall).
			var from_side := p.prev.y >= r.position.y and (p.prev.x < r.position.x or p.prev.x > r.end.x)
			return {"where": &"scale" if from_side else &"cup", "index": c}
		var plat := Rect2(r.position.x - scale_overhang, r.end.y, r.size.x + scale_overhang * 2.0, 6.0)
		if plat.has_point(p.pos):
			return {"where": &"scale", "index": c}
	for k in supplies.size():
		if supplies[k].has_point(p.pos):
			return {"where": &"supply", "index": k}
	if p.prev.y < bin.position.y and p.pos.y >= bin.position.y and p.pos.x >= bin.position.x and p.pos.x <= bin.end.x:
		return {"where": &"bin", "index": -1}
	if bin.has_point(p.pos):
		return {"where": &"bin", "index": -1}
	if p.pos.y >= bounds.end.y or p.pos.x < bounds.position.x - 40.0 or p.pos.x > bounds.end.x + 40.0:
		return {"where": &"floor", "index": -1}
	return {}


## Right click with a load (Stalker, 2026-12-17: "let right click allow you to empty your shovel
## back into the supply"): every grain on the blade goes straight back to its supply. Returns the
## cells taken off. Grains already falling land as usual.
func empty_back() -> float:
	var cells := 0.0
	for i in range(pieces.size() - 1, -1, -1):
		var p := pieces[i]
		if p.on_blade:
			cells += p.fuel
			pieces.remove_at(i)
	return cells
