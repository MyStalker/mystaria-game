class_name ForgingWorkpiece
extends RefCounted
## The metal on the anvil: a small grid where each cell holds some metal (1.0 = a finished,
## flat cell). Pure rules with no drawing, so tests and scripted players can use it directly.
##
## Hammer: metal ABOVE the flat thickness ("excess") in the struck cell is pushed into the
## neighbouring cell on the side that was hit, or spread four ways when hit near the centre.
## A flat cell cannot be thinned by hammering, so cells settle at exactly 1.0 when worked well.
## Chisel: on a thick cell it trims the excess off the top; on a flat or thin cell it cuts into
## the metal itself.

var columns: int
var rows: int
var flat: float = 1.0
## Metal per cell, row by row.
var metal: PackedFloat32Array
## 1 where the target shape is, 0 elsewhere.
var target: PackedByteArray
## Where the billet started (for drawing the start, and for tests).
var billet: PackedByteArray
## Metal the finished shape needs (target cells x flat thickness).
var target_mass: float = 0.0
var start_mass: float = 0.0
## Everything the chisel has cut away, and the part of it that the shape needed.
var cut_total: float = 0.0
var cut_needed: float = 0.0

const EPS := 0.0005
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]


## Builds a workpiece from shape rows ("." empty, "#" shape, "B" shape with billet on it).
## The billet holds the shape's metal plus `spare_share`, spread evenly over its cells.
static func from_rows(shape_rows: PackedStringArray, spare_share: float, flat_thickness: float = 1.0) -> ForgingWorkpiece:
	var wp := ForgingWorkpiece.new()
	wp.flat = flat_thickness
	wp.rows = shape_rows.size()
	wp.columns = shape_rows[0].length() if wp.rows > 0 else 0
	var n := wp.columns * wp.rows
	wp.metal.resize(n)
	wp.target.resize(n)
	wp.billet.resize(n)
	var billet_cells := 0
	var target_cells := 0
	for y in wp.rows:
		for x in wp.columns:
			var ch := shape_rows[y][x]
			var i := y * wp.columns + x
			wp.target[i] = 1 if ch == "#" or ch == "B" else 0
			wp.billet[i] = 1 if ch == "B" else 0
			target_cells += wp.target[i]
			billet_cells += wp.billet[i]
	wp.target_mass = target_cells * wp.flat
	if billet_cells == 0:
		push_warning("ForgingWorkpiece: shape has no billet cells (B)")
		return wp
	var per_cell := wp.target_mass * (1.0 + spare_share) / billet_cells
	for i in n:
		wp.metal[i] = per_cell if wp.billet[i] == 1 else 0.0
	wp.start_mass = wp.total_mass()
	return wp


## A piece cast in a mould of the target shape (casting's forge_shape moulds), instead of a
## billet. Every shape cell already holds metal, the way a pour settles: the thick body (the "B"
## cells) holds extra, shape cells next to it are nearly full and the thin edges further out run
## short. `evenness` (0 to 1) is how well the casting filled out: a better casting leaves the
## edges less short. Even the best casting starts below a passing match, so it must be forged. The same total metal as a billet (shape plus the spare), so
## forging still pushes the body's excess out to the edges and trims the spare.
static func from_casting(shape_rows: PackedStringArray, spare_share: float, flat_thickness: float = 1.0,
		evenness: float = 0.5, fill_thin: Vector2 = Vector2(0.2, 0.5), fill_near: Vector2 = Vector2(0.5, 0.75)) -> ForgingWorkpiece:
	var wp := from_rows(shape_rows, spare_share, flat_thickness)
	var body: Array[int] = []
	var total := wp.total_mass()
	var used := 0.0
	var e := clampf(evenness, 0.0, 1.0)
	for i in wp.metal.size():
		if wp.target[i] == 0:
			continue
		if wp.billet[i] == 1:
			body.append(i)
			continue
		var near := false
		for d in DIRS:
			var c := wp.cell_of(i) + d
			if wp.in_grid(c) and wp.billet[wp.index(c)] == 1:
				near = true
		var share := lerpf(fill_near.x, fill_near.y, e) if near else lerpf(fill_thin.x, fill_thin.y, e)
		wp.metal[i] = share * wp.flat
		used += wp.metal[i]
	if body.is_empty():
		return wp
	for i in body:
		wp.metal[i] = (total - used) / body.size()
	wp.start_mass = wp.total_mass()
	return wp


func duplicate_state() -> ForgingWorkpiece:
	var wp := ForgingWorkpiece.new()
	wp.columns = columns
	wp.rows = rows
	wp.flat = flat
	wp.metal = metal.duplicate()
	wp.target = target
	wp.billet = billet
	wp.target_mass = target_mass
	wp.start_mass = start_mass
	wp.cut_total = cut_total
	wp.cut_needed = cut_needed
	return wp


func in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func index(cell: Vector2i) -> int:
	return cell.y * columns + cell.x


func cell_of(i: int) -> Vector2i:
	return Vector2i(i % columns, i / columns)


func at(cell: Vector2i) -> float:
	return metal[index(cell)] if in_grid(cell) else 0.0


func is_target(cell: Vector2i) -> bool:
	return in_grid(cell) and target[index(cell)] == 1


func excess(cell: Vector2i) -> float:
	return maxf(0.0, at(cell) - flat)


func total_mass() -> float:
	var t := 0.0
	for m in metal:
		t += m
	return t


## Shape match, 0 to 1: metal where the shape wants it, against metal anywhere plus metal missing.
## Overfilled cells, spill outside the outline and gaps all lower it. 1.0 is a perfect piece.
func match_ratio() -> float:
	var overlap := 0.0
	var union := 0.0
	for i in metal.size():
		var t := flat if target[i] == 1 else 0.0
		overlap += minf(metal[i], t)
		union += maxf(metal[i], t)
	return overlap / union if union > 0.0 else 0.0


## Cells a blow affects: the struck cell, plus the two cells beside it (across `dir`) for a
## wide (heavy) tool.
func footprint(cell: Vector2i, dir: Vector2i, wide: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = [cell]
	if wide:
		var side := Vector2i(dir.y, dir.x) if dir != Vector2i.ZERO else Vector2i(1, 0)
		if side == Vector2i.ZERO:
			side = Vector2i(1, 0)
		for c in [cell - side, cell + side]:
			if in_grid(c):
				out.append(c)
	return out


## A hammer blow. Pushes up to `amount` of each footprint cell's excess one cell along `dir`, or
## spreads it evenly to the in-grid neighbours when `dir` is zero. Metal never leaves the anvil.
## Returns {"moved": total metal moved, "to": [cells that received metal]}.
func hammer(cell: Vector2i, dir: Vector2i, amount: float, wide: bool = false) -> Dictionary:
	var moved := 0.0
	var to: Array[Vector2i] = []
	if not in_grid(cell) or amount <= 0.0:
		return {"moved": 0.0, "to": to}
	for src in footprint(cell, dir, wide):
		var a := minf(excess(src), amount)
		if a <= EPS:
			continue
		if dir == Vector2i.ZERO:
			var neighbours: Array[Vector2i] = []
			for d in DIRS:
				if in_grid(src + d):
					neighbours.append(src + d)
			if neighbours.is_empty():
				continue
			metal[index(src)] -= a
			for nb in neighbours:
				metal[index(nb)] += a / neighbours.size()
				to.append(nb)
			moved += a
		else:
			var dest := src + dir
			if not in_grid(dest):
				continue
			metal[index(src)] -= a
			metal[index(dest)] += a
			to.append(dest)
			moved += a
	return {"moved": moved, "to": to}


## A chisel blow: cuts up to `amount` out of the struck cell (and the cells either side for a
## wide tool). A thick cell loses only its excess; a flat or thin one is cut into. Returns {"cut": metal removed, "needed": the part of it the shape needed}.
func chisel(cell: Vector2i, amount: float, wide: bool = false) -> Dictionary:
	var cut := 0.0
	var needed := 0.0
	if not in_grid(cell) or amount <= 0.0:
		return {"cut": 0.0, "needed": 0.0}
	for c in footprint(cell, Vector2i.ZERO, wide):
		var i := index(c)
		# A thick cell has its excess trimmed off the top first; only a flat or thin cell is cut
		# into.
		var x := minf(metal[i] - flat, amount) if metal[i] > flat + EPS else minf(metal[i], amount)
		if x <= 0.0:
			continue
		var want := flat if target[i] == 1 else 0.0
		needed += maxf(0.0, minf(x, want - (metal[i] - x)))
		metal[i] -= x
		if metal[i] < EPS:
			metal[i] = 0.0
		cut += x
	cut_total += cut
	cut_needed += needed
	return {"cut": cut, "needed": needed}


# --- Helpers for scripted players and the hover preview -----------------------------------------

## Target cells still short of metal.
func deficit_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in metal.size():
		if target[i] == 1 and metal[i] < flat - EPS:
			out.append(cell_of(i))
	return out


## Cells outside the outline that hold metal.
func spill_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in metal.size():
		if target[i] == 0 and metal[i] > EPS:
			out.append(cell_of(i))
	return out


## Steps from every cell to the nearest of `sources`, walking only through `through` cells
## (a callable cell -> bool) after the first step. Unreached cells get -1.
func distances_from(sources: Array[Vector2i], through: Callable) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(metal.size())
	dist.fill(-1)
	var queue: Array[Vector2i] = []
	for s in sources:
		dist[index(s)] = 0
		queue.append(s)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in DIRS:
			var nb := c + d
			if not in_grid(nb) or dist[index(nb)] != -1:
				continue
			dist[index(nb)] = dist[index(c)] + 1
			if through.call(nb):
				queue.append(nb)
	return dist
