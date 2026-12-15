class_name AlloyingBed
extends RefCounted
## The mixing crucible as a grid of powder cells (placeholder for real powder art). It follows
## the smelting firebox's dust model: powder falls into columns and settles from the bottom up,
## and a heap steeper than the powder's angle of repose slides sideways. Here each cell also
## holds a share of every ingredient, so a cell can be pure iron, pure coal, or anything between.
##
##   Pouring   grains leave a spout, fall for fall_seconds (drawn, not yet counted) and land on
##             the top of the column under them as pure cells of their ingredient.
##   Stirring  the paddle blends every cell it passes through toward the average of the cells
##             around it. Blending conserves each ingredient exactly; it only evens them out.
##   Evenness  1 - (spread of the cells' shares around the whole charge's shares) / (that spread
##             for a fully separated charge). 0 = every cell pure, 1 = every cell the same.
##
## Units: column 0 (left wall) to cols, row 0 (the bottom) to rows, y up. Everything runs on
## fixed steps from the minigame's clock and a seeded generator, so a scripted player repeats
## exactly. The minigame owns this object; drawing only reads it.


class Grain:
	extends RefCounted
	var kind: int = 0
	var x: float = 0.0
	var t: float = 0.0
	## Height it fell from, in rows above the crucible's bottom (for drawing only).
	var y0: float = 0.0


var cols: int = 48
var rows: int = 22
var kinds: int = 2
var repose_step: int = 2
## Height of each column, in cells.
var heights := PackedInt32Array()
## Ingredient shares: index ((col * rows) + row) * kinds + kind.
var shares := PackedFloat32Array()
## Grains still in the air.
var falling: Array[Grain] = []
var rng := RandomNumberGenerator.new()
## Cells that could not land because the crucible was full.
var spilled: int = 0
## Cells of each ingredient that have landed. The proportions come from these: stirring moves
## powder around and never changes what was loaded.
var landed := PackedInt32Array()


func _init(p_cols: int, p_rows: int, p_kinds: int, p_repose: int, seed: int) -> void:
	cols = maxi(p_cols, 4)
	rows = maxi(p_rows, 4)
	kinds = maxi(p_kinds, 1)
	repose_step = maxi(p_repose, 1)
	rng.seed = seed
	heights.resize(cols)
	shares.resize(cols * rows * kinds)
	landed.resize(kinds)


func _idx(col: int, row: int) -> int:
	return (col * rows + row) * kinds


# --- Readouts -----------------------------------------------------------------------------------

## Cells settled in the crucible.
func filled() -> int:
	var n := 0
	for h in heights:
		n += h
	return n


## Settled amount of each ingredient, in cells (what has landed).
func totals() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(kinds)
	for k in kinds:
		out[k] = landed[k]
	return out


## Average blend of the cells as they lie now (for the evenness).
func cell_mean() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(kinds)
	var n := 0
	for c in cols:
		for r in heights[c]:
			var i := _idx(c, r)
			n += 1
			for k in kinds:
				out[k] += shares[i + k]
	if n > 0:
		for k in kinds:
			out[k] /= n
	return out


## Share of each ingredient in what has settled (all 0 when empty).
func settled_shares() -> PackedFloat32Array:
	var t := totals()
	var n := float(filled())
	if n > 0.0:
		for k in kinds:
			t[k] /= n
	return t


## Grains of each ingredient still in the air.
func in_flight() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(kinds)
	for g in falling:
		out[g.kind] += 1
	return out


## The shares of one cell.
func cell(col: int, row: int) -> PackedFloat32Array:
	var i := _idx(col, row)
	return shares.slice(i, i + kinds)


## 0 (every cell a pure ingredient) to 1 (every cell the same blend). 1 for an empty crucible or
## a single ingredient.
func evenness() -> float:
	var n := filled()
	if n == 0:
		return 1.0
	var mean := cell_mean()
	var separated := 0.0
	for k in kinds:
		separated += mean[k] * (1.0 - mean[k])
	if separated <= 0.000001:
		return 1.0
	var sq := 0.0
	for c in cols:
		for r in heights[c]:
			var i := _idx(c, r)
			for k in kinds:
				var d := shares[i + k] - mean[k]
				sq += d * d
	return clampf(1.0 - sqrt(sq / n) / sqrt(separated), 0.0, 1.0)


# --- Changes ------------------------------------------------------------------------------------

## Starts one grain of `kind` falling at column position `x` (it lands after `fall_seconds`).
## `from_row` is only where it is drawn from (rows above the bottom; default just over the rim).
func drop(kind: int, x: float, from_row: float = -1.0) -> void:
	var g := Grain.new()
	g.kind = kind
	g.x = clampf(x, 0.0, cols - 0.001)
	g.y0 = from_row if from_row >= 0.0 else rows + 4.0
	falling.append(g)


## Ingredients in the crucible (settled or still falling), as a list of kinds.
func kinds_present() -> Array[int]:
	var out: Array[int] = []
	var air := in_flight()
	for k in kinds:
		if landed[k] > 0 or air[k] > 0:
			out.append(k)
	return out


## Empties the crucible: every cell, every grain in the air, the counts of what was loaded.
## Returns how many cells of each ingredient were taken out (settled plus falling).
func clear() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(kinds)
	var air := in_flight()
	for k in kinds:
		out[k] = landed[k] + air[k]
		landed[k] = 0
	falling.clear()
	heights.fill(0)
	shares.fill(0.0)
	spilled = 0
	return out


## Lands every grain in the air at once (when the charge is tipped out or put down).
func land_all() -> void:
	for g in falling:
		_land(g.kind, int(g.x))
	falling.clear()
	relax(cols)


## Advances falling grains and lets heaps slide.
func step(dt: float, fall_seconds: float) -> int:
	var landed := 0
	var still: Array[Grain] = []
	for g in falling:
		g.t += dt
		if g.t >= fall_seconds:
			_land(g.kind, int(g.x))
			landed += 1
		else:
			still.append(g)
	falling = still
	relax(4)
	return landed


## Lets heaps steeper than the angle of repose slide, `passes` sweeps at most.
func relax(passes: int) -> void:
	for p in passes:
		var moved := false
		var left_to_right := p % 2 == 0
		for j in cols - 1:
			var i := j if left_to_right else cols - 2 - j
			var d := heights[i] - heights[i + 1]
			if d > repose_step:
				_move_top(i, i + 1)
				moved = true
			elif -d > repose_step:
				_move_top(i + 1, i)
				moved = true
		if not moved:
			return


## Stirs along the paddle's recent path (`wake`: points in column, row units, y up, newest last):
## every cell within `radius` of the path is blended toward the average of all of them by
## `amount` (0 to 1, from how far the paddle moved). The whole wake swirls together, so stirring
## carries powder along the paddle's path and not only around it, and since every cell moves
## toward the same average the amount of each ingredient never changes. Returns the number of
## cells touched.
func stir(wake: Array[Vector2], radius: float, amount: float) -> int:
	if amount <= 0.0 or wake.is_empty():
		return 0
	var mark := PackedByteArray()
	mark.resize(cols * rows)
	var picked := PackedInt32Array()
	var mean := PackedFloat32Array()
	mean.resize(kinds)
	var r2 := radius * radius
	for center in wake:
		var c0 := maxi(int(floor(center.x - radius)), 0)
		var c1 := mini(int(ceil(center.x + radius)), cols - 1)
		var r0 := maxi(int(floor(center.y - radius)), 0)
		for c in range(c0, c1 + 1):
			var r1 := mini(int(ceil(center.y + radius)), heights[c] - 1)
			for r in range(r0, r1 + 1):
				if mark[c * rows + r] != 0:
					continue
				var d := Vector2(c + 0.5, r + 0.5) - center
				if d.length_squared() > r2:
					continue
				mark[c * rows + r] = 1
				var i := _idx(c, r)
				picked.append(i)
				for k in kinds:
					mean[k] += shares[i + k]
	if picked.size() < 2:
		return picked.size()
	for k in kinds:
		mean[k] /= picked.size()
	var f := clampf(amount, 0.0, 1.0)
	for i in picked:
		for k in kinds:
			shares[i + k] += (mean[k] - shares[i + k]) * f
	return picked.size()


## The paddle drags powder off the heaps it passes: moves up to `moves` cells, each from the top
## of the highest column between c0 and c1 (and one either side) to the lowest, until that
## stretch is level to within one cell.
func level(c0: int, c1: int, moves: int) -> int:
	var lo := clampi(mini(c0, c1) - 1, 0, cols - 1)
	var hi := clampi(maxi(c0, c1) + 1, 0, cols - 1)
	var done := 0
	for m in moves:
		var top := lo
		var bottom := lo
		for i in range(lo, hi + 1):
			if heights[i] > heights[top]:
				top = i
			if heights[i] < heights[bottom]:
				bottom = i
		if heights[top] - heights[bottom] < 2:
			break
		_move_top(top, bottom)
		done += 1
	return done


## Plain values for a suspended workpiece.
func save_state() -> Dictionary:
	land_all()
	return {"heights": Array(heights), "shares": Array(shares), "landed": Array(landed), "spilled": spilled}


func restore_state(state: Dictionary) -> void:
	var h: Array = state.get("heights", [])
	var s: Array = state.get("shares", [])
	if h.size() != cols or s.size() != shares.size():
		return
	for c in cols:
		heights[c] = int(h[c])
	for i in s.size():
		shares[i] = float(s[i])
	var l: Array = state.get("landed", [])
	for k in mini(l.size(), kinds):
		landed[k] = int(l[k])
	spilled = int(state.get("spilled", 0))
	falling.clear()


func _land(kind: int, col: int) -> void:
	# The grain settles on its own column; on a full one it rolls to the nearest column with room.
	var target := -1
	for off in cols:
		for c in [col - off, col + off]:
			if c >= 0 and c < cols and heights[c] < rows:
				target = c
				break
		if target >= 0:
			break
	if target < 0:
		spilled += 1
		return
	var i := _idx(target, heights[target])
	for k in kinds:
		shares[i + k] = 1.0 if k == kind else 0.0
	heights[target] += 1
	landed[kind] += 1


func _move_top(from: int, to: int) -> void:
	if heights[from] <= 0 or heights[to] >= rows:
		return
	var src := _idx(from, heights[from] - 1)
	var dst := _idx(to, heights[to])
	for k in kinds:
		shares[dst + k] = shares[src + k]
		shares[src + k] = 0.0
	heights[from] -= 1
	heights[to] += 1
