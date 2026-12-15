class_name SmeltingFirebox
extends RefCounted
## The fire bed under the crucible, as a small 2D physics world (placeholder for real physics art).
##
##   Coal pieces  circles with gravity, momentum and collisions (position-based dynamics). Their
##                area follows the fuel they hold, so they shrink as they burn. Once dropped in,
##                the player can only move them with the brush or break them with the hammer.
##                Each piece has durability (hit points, more for bigger pieces): hammer blows
##                wear it down and the piece breaks only when it reaches 0. Tiny pieces cannot be
##                broken further.
##   Dust         ash from burnt coal and powder from broken coal. Grains fall straight down
##                through the gaps between coal pieces and settle at the bottom in columns,
##                sliding off steep heaps. Coal rests on top of the dust, so dust that is left
##                there fills the fuel box from the bottom.
##   Brush        a bristle head the player sweeps along. It shoves light coal in the direction it
##                faces, is stopped by heavy lumps, and destroys any dust it touches.
##
## Units: x 0 (left wall) to width, y 0 (the grate under the crucible) to height (the floor), y
## down. Everything runs on fixed steps from step(); nothing reads the wall clock, so it is
## deterministic for a given seed and the same at any game speed. The minigame owns this object;
## the view only reads it.

const ASH := 0
const POWDER := 1


class Piece:
	extends RefCounted
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var vel := Vector2.ZERO
	var fuel: float = 0.3
	var r: float = 6.0
	## Ash owed by this piece that has not yet fallen off as a grain.
	var ash_owed: float = 0.0
	## True when resting on the floor, the dust or another piece (friction applies).
	var on_floor: bool = false
	## True if the brush shoved it this step (it moves with the bristles, it is not thrown).
	var brushed: bool = false
	## Small per-piece random value for drawing (shape, glow flicker).
	var look: float = 0.0
	## Hit points left before a hammer blow breaks it, and what it had undamaged. Both follow the
	## piece's fuel (coal_durability_per_lump x fuel), so a piece that burns down gets weaker but
	## keeps its cracks. Set by add_piece().
	var durability: float = 1.0
	var durability_max: float = 1.0


class Grain:
	extends RefCounted
	var pos := Vector2.ZERO
	var vy: float = 0.0
	var kind: int = ASH


var cfg: SmeltingConfig
var width: float = 100.0
var height: float = 60.0
var pieces: Array[Piece] = []
## Settled dust, one array per column, bottom grain first (values ASH or POWDER).
var columns: Array[Array] = []
## Dust still falling.
var falling: Array[Grain] = []
var rng := RandomNumberGenerator.new()

# --- Brush (set by the minigame before each step) -----------------------------------------------

var brush_active: bool = false
## Where the bristle head is, in firebox units.
var brush_rect := Rect2()
## +1 sweeping right, -1 sweeping left.
var brush_facing: float = 1.0
## Pieces holding more fuel than this do not budge; the brush stops against them.
var brush_push_max_fuel: float = 0.35
## True if the head touched a lump too heavy to move during the last step.
var brush_blocked: bool = false
## The heavy lump the head was stopped by (or null).
var brush_blocker: Piece = null
## True if the head was stopped by more coal than it can shove at once (a row of pieces pressed
## together) during the last step.
var brush_jammed: bool = false

# --- Totals for the review ----------------------------------------------------------------------

var grains_brushed: int = 0
var powder_made: int = 0
## Pieces broken by the hammer.
var pieces_broken: int = 0


func _init(p_cfg: SmeltingConfig, seed: int) -> void:
	cfg = p_cfg
	width = cfg.firebox_width
	height = cfg.firebox_height
	rng.seed = seed
	columns.resize(maxi(cfg.dust_columns, 4))
	for i in columns.size():
		columns[i] = []


# --- Readouts -----------------------------------------------------------------------------------

func column_width() -> float:
	return width / columns.size()


func column_of(x: float) -> int:
	return clampi(int(x / column_width()), 0, columns.size() - 1)


## Height of the settled dust in column `i`, in firebox units.
func dust_height(i: int) -> float:
	return columns[i].size() * cfg.grain_height


## Highest settled dust between x0 and x1.
func dust_top(x0: float, x1: float) -> float:
	var h := 0.0
	for i in range(column_of(x0), column_of(x1) + 1):
		h = maxf(h, dust_height(i))
	return h


## Grains of dust in the box (settled and falling), counted by kind: [ash, powder].
func dust_counts() -> Vector2i:
	var a := 0
	var p := 0
	for c in columns:
		for k in c:
			if k == ASH:
				a += 1
			else:
				p += 1
	for g in falling:
		if g.kind == ASH:
			a += 1
		else:
			p += 1
	return Vector2i(a, p)


func dust_grains() -> int:
	var n := falling.size()
	for c in columns:
		n += c.size()
	return n


## Coal burning in the bed, in lumps.
func fuel() -> float:
	var f := 0.0
	for p in pieces:
		f += p.fuel
	return f


## Where the heat sits across the bed: -1 all against the left wall, +1 the right, 0 even. The
## fuel-weighted position of the coal, each piece counting in proportion to its distance from the
## middle, fully from balance_neutral_half_width out.
func balance() -> float:
	var total := 0.0
	var moment := 0.0
	var half := width * 0.5
	var soft := maxf(cfg.balance_neutral_half_width, 0.001)
	for p in pieces:
		total += p.fuel
		moment += p.fuel * clampf((p.pos.x - half) / soft, -1.0, 1.0)
	if total <= 0.0001:
		return 0.0
	return moment / total


## Heat across the bed in `n` strips, left to right, each 0 to 1 of the hottest (for the view).
func heat_strips(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var spread := cfg.coal_heat_spread
	for i in n:
		var x := (i + 0.5) * width / n
		var h := 0.0
		for p in pieces:
			var d := (p.pos.x - x) / maxf(spread, 0.001)
			h += p.fuel * exp(-d * d)
		out[i] = h
	var top := 0.0
	for v in out:
		top = maxf(top, v)
	if top > 0.0:
		for i in n:
			out[i] /= top
	return out


## The highest y at x where something already lies (coal or settled dust); 0 = full to the grate.
func surface_y(x: float) -> float:
	var y := height - dust_top(x - 1.0, x + 1.0)
	for p in pieces:
		var dx := absf(p.pos.x - x)
		if dx < p.r:
			y = minf(y, p.pos.y - sqrt(p.r * p.r - dx * dx))
	return maxf(y, 0.0)


static func radius_for(fuel_lumps: float, per_lump: float) -> float:
	return maxf(per_lump * sqrt(maxf(fuel_lumps, 0.0)), 1.0)


# --- Changes ------------------------------------------------------------------------------------

## Adds a piece of coal at `pos` (it falls from there).
func add_piece(pos: Vector2, fuel_lumps: float, vel := Vector2.ZERO) -> Piece:
	var p := Piece.new()
	p.fuel = fuel_lumps
	p.r = radius_for(fuel_lumps, cfg.coal_radius_per_lump)
	p.pos = Vector2(clampf(pos.x, p.r, width - p.r), clampf(pos.y, p.r, height - p.r))
	p.prev = p.pos
	p.vel = vel
	p.look = rng.randf()
	p.durability_max = max_durability(fuel_lumps)
	p.durability = p.durability_max
	pieces.append(p)
	return p


## Lays `grains` of ash evenly across the floor (the ash already there when the step begins).
func lay_ash(grains: int) -> void:
	for i in grains:
		columns[(i * 7) % columns.size()].append(ASH)


## Burns `lumps` of fuel across the bed, more from bigger pieces (more surface). Burnt fuel turns
## into ash (`ash_per_lump` grains-worth) that falls from the piece as grains.
func burn(lumps: float) -> void:
	if lumps <= 0.0 or pieces.is_empty():
		return
	var weight := 0.0
	for p in pieces:
		weight += p.r
	var left := lumps
	for i in range(pieces.size() - 1, -1, -1):
		var p := pieces[i]
		var share := minf(p.fuel, lumps * p.r / weight)
		p.fuel -= share
		left -= share
		p.ash_owed += share * cfg.ash_per_coal / maxf(cfg.ash_per_grain, 0.0001)
		while p.ash_owed >= 1.0:
			p.ash_owed -= 1.0
			_spawn_grain(p.pos + Vector2(rng.randf_range(-p.r, p.r) * 0.8, rng.randf_range(0.0, p.r * 0.8)), ASH)
		if p.fuel <= cfg.coal_min_fuel:
			if p.ash_owed > 0.5:
				_spawn_grain(p.pos, ASH)
			pieces.remove_at(i)
		else:
			p.r = radius_for(p.fuel, cfg.coal_radius_per_lump)
			# Burning down weakens it in proportion; the cracks (the share lost) stay.
			var full := max_durability(p.fuel)
			if p.durability_max > 0.0:
				p.durability *= full / p.durability_max
			p.durability_max = full


## Hit points a piece holding `fuel_lumps` of coal starts with: coal_durability_per_lump x fuel,
## so a big lump takes several full blows and a small piece one decent one.
func max_durability(fuel_lumps: float) -> float:
	return maxf(cfg.coal_durability_per_lump * fuel_lumps, 0.001)


## True if the hammer can still break this piece (tiny bits cannot be broken further).
func breakable(p: Piece) -> bool:
	return p.fuel >= cfg.coal_unbreakable_below


## How damaged a piece is, 0 (whole) to 1 (about to break). Always 0 for tiny bits.
func damage_share(p: Piece) -> float:
	if not breakable(p) or p.durability_max <= 0.0:
		return 0.0
	return clampf(1.0 - p.durability / p.durability_max, 0.0, 1.0)


## Where a hammer brought straight down at `x` lands: on top of whatever lies highest there (coal
## or settled dust), or on the floor.
func strike_point(x: float) -> Vector2:
	var cx := clampf(x, 0.0, width)
	return Vector2(cx, surface_y(cx))


## The piece a hammer landing at `point` hits squarely: the nearest piece whose surface is within
## `head_radius` of it (null if none).
func piece_under(point: Vector2, head_radius: float) -> Piece:
	var best: Piece = null
	var best_d := INF
	for p in pieces:
		var d := p.pos.distance_to(point) - p.r
		if d <= head_radius and d < best_d:
			best = p
			best_d = d
	return best


## A hammer blow lands at `point` carrying `damage` hit points. The piece under the head
## (piece_under) takes all of it; the coal around it (pieces whose surface is within
## `splash_radius` of that piece's surface, or of `point` if nothing was hit squarely) takes
## `splash_share` of it: the shock goes through coal that touches. A piece breaks only when its durability reaches 0: into 2 or 3 smaller
## pieces, losing break_powder_share of its fuel as powder (wholly to powder if what is left is
## too small to split). Tiny pieces (below coal_unbreakable_below) take no damage. Returns
## {"hit": the piece hit squarely or null, "damaged": pieces that took damage, "broken": pieces
## that broke, "powder_fuel": lumps turned to powder}.
func hammer(point: Vector2, damage: float, head_radius: float, splash_radius: float, splash_share: float) -> Dictionary:
	var out := {"hit": null, "damaged": 0, "broken": 0, "powder_fuel": 0.0}
	if damage <= 0.0:
		return out
	var main := piece_under(point, head_radius)
	out.hit = main
	var struck: Array[Piece] = []
	var dmg: Array[float] = []
	for p in pieces:
		if not breakable(p):
			continue
		if p == main:
			struck.append(p)
			dmg.append(damage)
		elif _gap(p, main, point) <= splash_radius:
			struck.append(p)
			dmg.append(damage * splash_share)
	for i in struck.size():
		var p := struck[i]
		if dmg[i] <= 0.0:
			continue
		out.damaged += 1
		p.durability = maxf(0.0, p.durability - dmg[i])
		if p.durability <= 0.0001:
			out.powder_fuel += _break(p)
			out.broken += 1
	return out


## Distance between `p`'s surface and the piece hit squarely (or the strike point).
func _gap(p: Piece, main: Piece, point: Vector2) -> float:
	if main == null:
		return p.pos.distance_to(point) - p.r
	return p.pos.distance_to(main.pos) - p.r - main.r


## Breaks a piece into 2 or 3 smaller ones (each starting whole) plus powder. Returns the fuel
## lost as powder.
func _break(p: Piece) -> float:
	pieces.erase(p)
	pieces_broken += 1
	var powder := p.fuel * cfg.break_powder_share
	var rest := p.fuel - powder
	if rest < cfg.break_min_piece_fuel * 2.0:
		powder = p.fuel
		rest = 0.0
	var grains := maxi(1, roundi(powder / maxf(cfg.powder_fuel_per_grain, 0.0001)))
	for g in grains:
		_spawn_grain(p.pos + Vector2(rng.randf_range(-p.r, p.r), rng.randf_range(-p.r, p.r) * 0.5), POWDER)
	powder_made += grains
	if rest > 0.0:
		var parts := clampi(int(rest / cfg.break_min_piece_fuel), 2, 3)
		for k in parts:
			var a := TAU * (k + rng.randf() * 0.5) / parts
			var off := Vector2(cos(a), sin(a)) * p.r * 0.5
			add_piece(p.pos + off, rest / parts, off.normalized() * cfg.break_scatter_speed)
	return powder


## One fixed physics step.
func step(dt: float) -> void:
	brush_blocked = false
	brush_blocker = null
	brush_jammed = false
	var g := cfg.box_gravity
	for p in pieces:
		p.prev = p.pos
		p.on_floor = false
		p.brushed = false
		p.vel.y += g * dt
		p.vel *= maxf(0.0, 1.0 - cfg.coal_damping * dt)
		p.pos += p.vel * dt
	for it in cfg.solver_iterations:
		if brush_active:
			_brush_on_pieces()
		_collide_pieces()
		_bounds()
	if brush_active:
		_check_jam()
	var max_speed := cfg.coal_max_speed
	for p in pieces:
		# Resting coal grips what it rests on, so heaps hold their shape instead of flattening
		# (lumps are not marbles).
		if p.on_floor and absf(p.pos.x - p.prev.x) < cfg.coal_grip_speed * dt:
			p.pos.x = lerpf(p.pos.x, p.prev.x, cfg.coal_grip)
		p.vel = (p.pos - p.prev) / dt
		if p.brushed:
			p.vel.x = 0.0
		if p.on_floor:
			# Being lifted by what it rests on (ash settling underneath, a piece landing on a
			# neighbour) does not throw a piece into the air.
			p.vel.y = maxf(p.vel.y, 0.0)
			p.vel.x *= maxf(0.0, 1.0 - cfg.coal_floor_friction * dt)
		# Knocks between pieces nudge them aside; they do not send them flying.
		p.vel.x = clampf(p.vel.x, -cfg.coal_max_side_speed, cfg.coal_max_side_speed)
		if p.vel.length() > max_speed:
			p.vel = p.vel.normalized() * max_speed
	_fall_dust(dt)
	if brush_active:
		_brush_on_dust()
	_slide_dust()


# --- Internals ----------------------------------------------------------------------------------

func _spawn_grain(pos: Vector2, kind: int) -> void:
	var gr := Grain.new()
	gr.pos = Vector2(clampf(pos.x, 0.5, width - 0.5), clampf(pos.y, 0.0, height))
	gr.kind = kind
	falling.append(gr)


func _collide_pieces() -> void:
	var n := pieces.size()
	for i in n:
		var a := pieces[i]
		for j in range(i + 1, n):
			var b := pieces[j]
			var d := b.pos - a.pos
			var rr := a.r + b.r
			if absf(d.x) >= rr or absf(d.y) >= rr:
				continue
			var dist := d.length()
			if dist >= rr:
				continue
			var nrm := d / dist if dist > 0.0001 else Vector2(rng.randf_range(-1, 1), -1).normalized()
			var overlap := rr - dist
			# The upper piece rests on the lower one: it gets friction.
			if nrm.y > 0.4:
				a.on_floor = true
			elif nrm.y < -0.4:
				b.on_floor = true
			var total := a.fuel + b.fuel
			a.pos -= nrm * overlap * (b.fuel / total)
			b.pos += nrm * overlap * (a.fuel / total)


func _bounds() -> void:
	for p in pieces:
		p.pos.x = clampf(p.pos.x, p.r, width - p.r)
		if p.pos.y < p.r:
			p.pos.y = p.r
		var floor_y := height - dust_top(p.pos.x - p.r * 0.6, p.pos.x + p.r * 0.6) - p.r
		if p.pos.y >= floor_y - 0.05:
			p.on_floor = true
		if p.pos.y > floor_y:
			p.pos.y = floor_y


func _brush_on_pieces() -> void:
	var rect := brush_rect
	for p in pieces:
		var closest := Vector2(clampf(p.pos.x, rect.position.x, rect.end.x), clampf(p.pos.y, rect.position.y, rect.end.y))
		var d := p.pos - closest
		var dist := d.length()
		if dist >= p.r:
			continue
		if p.fuel > brush_push_max_fuel:
			brush_blocked = true
			brush_blocker = p
			continue
		# Shove it sideways out of the head, the way the brush sweeps (or back, if it sits behind
		# the head). Never up: bristles push coal along, they do not flick it.
		var side := brush_facing
		if signf(p.pos.x - rect.get_center().x) == -brush_facing and dist > 0.0001:
			side = -brush_facing
		var dy := 0.0
		if p.pos.y < rect.position.y:
			dy = rect.position.y - p.pos.y
		elif p.pos.y > rect.end.y:
			dy = p.pos.y - rect.end.y
		var half_chord := sqrt(maxf(p.r * p.r - dy * dy, 0.0))
		p.brushed = true
		var target := (rect.end.x + half_chord) if side > 0.0 else (rect.position.x - half_chord)
		# Bristles give: each pass of the solver moves the piece only part of the way, so coal
		# pressed against more coal pushes back and the head jams instead of bulldozing a row.
		p.pos.x = lerpf(p.pos.x, target, cfg.brush_shove)


## After solving: a light piece still pressed deep into the head means the coal ahead pushed
## back harder than the bristles can shove.
func _check_jam() -> void:
	var rect := brush_rect
	for p in pieces:
		if p.fuel > brush_push_max_fuel:
			continue
		var closest := Vector2(clampf(p.pos.x, rect.position.x, rect.end.x), clampf(p.pos.y, rect.position.y, rect.end.y))
		if p.r - p.pos.distance_to(closest) > cfg.brush_jam_overlap:
			brush_jammed = true
			return


func _fall_dust(dt: float) -> void:
	var g := cfg.box_gravity
	for i in range(falling.size() - 1, -1, -1):
		var gr := falling[i]
		gr.vy = minf(gr.vy + g * dt, cfg.dust_fall_speed)
		gr.pos.y += gr.vy * dt
		var c := column_of(gr.pos.x)
		if gr.pos.y >= height - dust_height(c) - cfg.grain_height * 0.5:
			columns[c].append(gr.kind)
			falling.remove_at(i)


func _brush_on_dust() -> void:
	var rect := brush_rect
	var gh := cfg.grain_height
	var cw := column_width()
	for i in columns.size():
		var x0 := i * cw
		if x0 + cw <= rect.position.x or x0 >= rect.end.x:
			continue
		var col: Array = columns[i]
		var keep: Array = []
		for k in col.size():
			var y_bot := height - k * gh
			var y_top := y_bot - gh
			if y_bot > rect.position.y and y_top < rect.end.y:
				grains_brushed += 1
			else:
				keep.append(col[k])
		columns[i] = keep
	for i in range(falling.size() - 1, -1, -1):
		if rect.has_point(falling[i].pos):
			falling.remove_at(i)
			grains_brushed += 1


## Steep heaps of dust slide: a column more than one grain taller than its neighbour sheds a
## grain into it (one pass a step, alternating direction so it stays even).
func _slide_dust() -> void:
	var n := columns.size()
	var flip := rng.randi() % 2 == 0
	for s in n:
		var i := s if flip else n - 1 - s
		for j in [i - 1, i + 1]:
			if j < 0 or j >= n:
				continue
			if columns[i].size() - columns[j].size() >= 2:
				columns[j].append(columns[i].pop_back())
				break
