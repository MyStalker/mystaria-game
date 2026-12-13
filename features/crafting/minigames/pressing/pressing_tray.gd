class_name PressingTray
extends SmeltingFirebox
## The die of the powder press: the smelting fire bed's physics (SmeltingFirebox) reused for ore.
##
##   Pieces   ore lumps. `fuel` holds the lump's ore in units (1.0 = one tungsten ore). They fall,
##            collide and settle exactly like coal in the fire bed.
##   Dust     tungsten powder (kind POWDER), in the same settled columns, falling grains and
##            sliding heaps as ash and coal powder.
##   Brush    shoves light lumps the same way. Unlike the fire bed's brush, it does not destroy
##            the powder it touches: it pushes it along ahead of the head, so it piles up in front
##            and drops into the low places it passes. Holding the head at a level screeds the
##            surface flat.
##
## New here: strike(), the crushing hammer. A lump takes cracks; when they add up to its
## toughness it shatters into powder and 2 or 3 smaller pieces, and until then every strike on a
## big lump chips a small fragment off it. Small pieces need one strike, big ones several.
##
## Powder is counted exactly: every unit of ore is always either in a lump or in grains, so a
## batch's powder never depends on how it was crushed.

var pcfg: PressingConfig
## Cracks each lump has taken, 0 to 1 of its toughness (Piece -> float).
var cracks: Dictionary = {}
## Ore loaded into the die so far, in units.
var loaded_ore: float = 0.0
## Grains the brush can still carry on this stroke (the minigame refills it each stroke). A weaker
## brush carries fewer, and its bristles slide over the rest.
var brush_carry_left: float = INF
## Bumped whenever the work changes (a strike, the brush moving something, a lump dropped in), so
## the minigame knows a press reading is out of date. Settling does not count.
var revision: int = 0

# --- Totals for the review ---
var strikes_landed: int = 0
var shatters: int = 0
var chips: int = 0

## Ore turned to powder that has not yet become a whole grain.
var _powder_owed: float = 0.0


func _init(p_cfg: PressingConfig, seed: int, p_height: float) -> void:
	super(p_cfg.tray, seed)
	pcfg = p_cfg
	width = p_cfg.die_width
	height = p_height


# --- Readouts -----------------------------------------------------------------------------------

## Ore still in lumps, in units.
func lump_ore() -> float:
	return fuel()


## Ore that is powder, in units.
func powder_ore() -> float:
	return dust_grains() * cfg.powder_fuel_per_grain + _powder_owed * cfg.powder_fuel_per_grain


## Toughness of a lump: how much strike work cracks it through.
func toughness(p: Piece) -> float:
	return pcfg.toughness_per_unit * pow(maxf(p.fuel, 0.0001), pcfg.toughness_exponent)


func crack_of(p: Piece) -> float:
	return cracks.get(p, 0.0)


## Grains in each column (settled only).
func column_counts() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(columns.size())
	for i in columns.size():
		out[i] = columns[i].size()
	return out


## Average column height in grains, counting grains still falling.
func mean_grains() -> float:
	return float(dust_grains()) / columns.size()


## What a press would show right now: {unevenness (share of the average height, past the
## tolerance), coarse (share of the ore still in lumps), mean (grains), deviations (per column,
## in grains, + above the average), evenness (0 to 1, the precision)}.
func report() -> Dictionary:
	var counts := column_counts()
	var mean := mean_grains()
	var dev := PackedFloat32Array()
	dev.resize(counts.size())
	var total := 0.0
	for i in counts.size():
		dev[i] = counts[i] - mean
		total += maxf(0.0, absf(dev[i]) - pcfg.even_tolerance_grains)
	var unevenness := total / counts.size() / maxf(mean, 0.001) if mean > 0.0 else 1.0
	var coarse := lump_ore() / maxf(loaded_ore, 0.0001) if loaded_ore > 0.0 else 1.0
	var evenness := 1.0 - unevenness / maxf(pcfg.unevenness_for_zero, 0.0001) - coarse * pcfg.coarse_penalty
	return {"unevenness": unevenness, "coarse": coarse, "mean": mean, "deviations": dev,
		"evenness": clampf(evenness, 0.0, 1.0)}


## Topmost point of anything in the die between x0 and x1 (lumps or powder): where the press
## face stops.
func top_between(x0: float, x1: float) -> float:
	var y := height - dust_top(x0, x1)
	for p in pieces:
		if p.pos.x + p.r > x0 and p.pos.x - p.r < x1:
			y = minf(y, p.pos.y - p.r)
	return maxf(y, 0.0)


# --- Changes ------------------------------------------------------------------------------------

## Tips one lump of `ore` units into the die at x (it falls from the top).
func load_lump(x: float, ore: float) -> Piece:
	var r := SmeltingFirebox.radius_for(ore, cfg.coal_radius_per_lump)
	var p := add_piece(Vector2(x, r + 0.5), ore, Vector2(rng.randf_range(-3.0, 3.0), 10.0))
	loaded_ore += ore
	revision += 1
	return p


## The crushing hammer comes down at `point` with `work` (strike_work x hammer power x how well
## the swing was timed). Returns {"hit": lumps hit, "shattered", "chipped", "powder": ore turned
## to powder}.
func strike(point: Vector2, work: float) -> Dictionary:
	var hit: Array[Piece] = []
	var shares: Array[float] = []
	for p in pieces:
		var d := p.pos.distance_to(point)
		if d <= pcfg.strike_radius + p.r * 0.5:
			hit.append(p)
			# Full work at the centre of the face, glancing_share at its edge.
			var k := clampf((d - p.r * 0.5) / maxf(pcfg.strike_radius, 0.001), 0.0, 1.0)
			shares.append(lerpf(1.0, pcfg.glancing_share, k))
	var out := {"hit": hit.size(), "shattered": 0, "chipped": 0, "powder": 0.0}
	if hit.is_empty():
		return out
	strikes_landed += 1
	revision += 1
	for i in hit.size():
		var p := hit[i]
		var dmg := work * shares[i] / maxf(toughness(p), 0.0001)
		var c := crack_of(p) + dmg
		if c >= 1.0:
			out.powder += _shatter(p)
			out.shattered += 1
		else:
			cracks[p] = c
			if p.fuel >= pcfg.chip_min_size:
				out.powder += _chip(p, point)
				out.chipped += 1
	return out


## Puts the die back exactly as a snapshot left it (see snapshot()).
func restore(state: Dictionary) -> void:
	pieces.clear()
	cracks.clear()
	falling.clear()
	for row: Array in state.get("pieces", []):
		var p := add_piece(Vector2(row[0], row[1]), row[2])
		if row[3] > 0.0:
			cracks[p] = row[3]
	var cols: Array = state.get("columns", [])
	for i in columns.size():
		columns[i] = []
		if i < cols.size():
			for k in int(cols[i]):
				columns[i].append(POWDER)
	loaded_ore = state.get("loaded_ore", 0.0)
	_powder_owed = state.get("powder_owed", 0.0)
	strikes_landed = state.get("strikes", 0)
	shatters = state.get("shatters", 0)
	chips = state.get("chips", 0)
	revision += 1


## Plain values only (for CraftWorkpiece.state). Falling grains are counted where they will land.
func snapshot() -> Dictionary:
	var rows: Array = []
	for p in pieces:
		rows.append([p.pos.x, p.pos.y, p.fuel, crack_of(p)])
	var cols: Array = []
	for c in columns:
		cols.append(c.size())
	for g in falling:
		cols[column_of(g.pos.x)] += 1
	return {"pieces": rows, "columns": cols, "loaded_ore": loaded_ore, "powder_owed": _powder_owed,
		"strikes": strikes_landed, "shatters": shatters, "chips": chips}


# --- Internals ----------------------------------------------------------------------------------

func _shatter(p: Piece) -> float:
	pieces.erase(p)
	cracks.erase(p)
	shatters += 1
	var powder := p.fuel * pcfg.shatter_powder_share
	var rest := p.fuel - powder
	if rest < pcfg.min_fragment * 2.0:
		powder = p.fuel
		rest = 0.0
	_make_powder(powder, p.pos, p.r)
	if rest > 0.0:
		var parts := clampi(int(rest / pcfg.min_fragment), 2, 3)
		for k in parts:
			var a := TAU * (k + rng.randf() * 0.5) / parts
			var off := Vector2(cos(a), sin(a) * 0.5) * p.r * 0.5
			add_piece(p.pos + off, rest / parts, off.normalized() * pcfg.scatter_speed)
	return powder


## A strike that does not crack a big lump through knocks a chip off the side facing away from
## the hammer.
func _chip(p: Piece, point: Vector2) -> float:
	chips += 1
	var chip := p.fuel * pcfg.chip_share
	var powder := chip * pcfg.chip_powder_share
	var frag := chip - powder
	if frag < pcfg.min_fragment:
		powder = chip
		frag = 0.0
	p.fuel -= chip
	p.r = SmeltingFirebox.radius_for(p.fuel, cfg.coal_radius_per_lump)
	_make_powder(powder, p.pos, p.r)
	if frag > 0.0:
		var side := signf(p.pos.x - point.x)
		if side == 0.0:
			side = 1.0 if rng.randf() < 0.5 else -1.0
		var fr := SmeltingFirebox.radius_for(frag, cfg.coal_radius_per_lump)
		add_piece(p.pos + Vector2(side * (p.r + fr + 0.3), -fr * 0.5), frag, Vector2(side * pcfg.scatter_speed, -pcfg.scatter_speed * 0.3))
	return powder


func _make_powder(ore: float, at: Vector2, spread: float) -> void:
	_powder_owed += ore / maxf(cfg.powder_fuel_per_grain, 0.0001)
	while _powder_owed >= 1.0 - 0.0001:
		_powder_owed -= 1.0
		_spawn_grain(at + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread) * 0.5), POWDER)
	_powder_owed = maxf(_powder_owed, 0.0)
	powder_made = dust_grains()


## The pressing brush pushes powder along instead of destroying it: every grain the head touches
## moves to just ahead of it (spread over brush_deposit_columns) and falls there. At a wall there
## is nowhere to push, so the powder stays.
func _brush_on_dust() -> void:
	var rect := brush_rect
	var gh := cfg.grain_height
	var cw := column_width()
	var spread := maxf(pcfg.brush_deposit_columns, 0.0) * cw
	var ahead_x := rect.end.x + 0.01 if brush_facing > 0.0 else rect.position.x - 0.01
	if ahead_x <= 0.0 or ahead_x >= width:
		return
	var moved := 0
	var moved_y: Array[float] = []
	for i in columns.size():
		var x0 := i * cw
		if x0 + cw <= rect.position.x or x0 >= rect.end.x:
			continue
		var col: Array = columns[i]
		# Take the grains the head touches from the top down, as many as it can still carry.
		var take: Array[int] = []
		for k in range(col.size() - 1, -1, -1):
			if moved_y.size() + take.size() >= brush_carry_left:
				break
			var y_bot := height - k * gh
			var y_top := y_bot - gh
			if y_bot > rect.position.y and y_top < rect.end.y:
				take.append(k)
		for k in take:
			moved_y.append(height - (k + 1) * gh)
			col.remove_at(k)
	for i in range(falling.size() - 1, -1, -1):
		if moved_y.size() >= brush_carry_left:
			break
		if rect.has_point(falling[i].pos):
			moved_y.append(falling[i].pos.y)
			falling.remove_at(i)
	for y in moved_y:
		var x := ahead_x + brush_facing * rng.randf_range(0.0, spread)
		_spawn_grain(Vector2(clampf(x, 0.5, width - 0.5), y), POWDER)
		moved += 1
	brush_carry_left -= moved
	if moved > 0:
		grains_brushed += moved
		revision += 1


## Powder holds a steeper heap than ash: a column sheds a grain into its neighbour only when it is
## slide_step_grains taller (the fire bed's ash slides at 2), so crushed ore stays where it fell
## until it is brushed.
func _slide_dust() -> void:
	var n := columns.size()
	var step := maxi(pcfg.slide_step_grains, 1)
	var flip := rng.randi() % 2 == 0
	for s in n:
		var i := s if flip else n - 1 - s
		for j in [i - 1, i + 1]:
			if j < 0 or j >= n:
				continue
			if columns[i].size() - columns[j].size() >= step:
				columns[j].append(columns[i].pop_back())
				break
