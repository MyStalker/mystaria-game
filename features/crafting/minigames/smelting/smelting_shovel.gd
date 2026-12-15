class_name SmeltingShovel
extends RefCounted
## The coal shovel as a small physics world (Stalker's Dec 15 playtest notes: coal should stay on
## the shovel by physics, spill when the shovel is handled clumsily, and the shovel must never flip
## over by itself).
##
##   Blade    a kinematic body that follows the mouse (`target`) through a critically damped
##            spring, with a top speed and a top acceleration: it lags a little behind a fast mouse
##            and has some weight. Its tilt is an angular spring pulled towards the tilt the player
##            holds (mouse wheel), pushed by the blade's own acceleration (a hard stop pitches the
##            tip down, a hard start pitches it up) and always clamped to [-tilt_up_limit,
##            tilt_down_limit]. Only tip() turns it past that limit to empty it.
##   Profile  side view, tip to the LEFT of the handle (Stalker, Dec 15 R4: "make sure both shovels
##            face the left"; `facing` -1): a heel wall at the handle end, a flat floor, and a small
##            lip ramp at the tip. All the physics works in the blade's own frame (u along to the
##            tip, v up from the floor), so `facing` +1 would give the old right-facing blade.
##   Pieces   coal circles with gravity, simulated in world space (position-based dynamics, as in
##            the firebox) and pushed out of the blade's profile and each other. Friction is
##            Coulomb-like: a piece sticks to the blade while its sideways push is less than the
##            grip times how hard it presses on the floor, so calm carrying holds a full load and
##            a sharp jerk, a hard stop or too much tilt makes coal slide over the lip.
##   Falling  a piece that leaves the profile falls freely. Inside the bed chamber (y 0 down, over
##            the bed) it is handed to the firebox (fuel there); the chamber walls keep it in.
##            Anywhere else it lands on the floor or the pile and goes back to the pile.
##
## Guesses (Dec 15, not yet played by Stalker): tilt is the mouse wheel; scooping is hold-to-fill
## with the pieces settling as they come (overfill rolls back onto the pile); spills off the bed go
## back to the pile rather than being lost; the blade enters the bed chamber through the furnace's
## side; the tip-out is a fixed turn-hold-return on one click. All numbers are in "Shovel physics"
## in smelting_config.gd.
##
## Units are firebox units (x right, y down, y 0 the grate, the bed is x 0 to firebox width); the
## coal pile sits to the left of the furnace at negative x. Everything runs on fixed steps from
## step(); nothing reads the wall clock, so it is deterministic for a given seed and the same at
## any game speed. The minigame owns this object; the view only reads it.

class Piece:
	extends RefCounted
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var vel := Vector2.ZERO
	var fuel: float = 0.3
	var r: float = 6.0
	## True while on (or in) the blade; false once it has fallen off.
	var on_blade: bool = true
	## Small per-piece random value for drawing (which coal painting, its turn).
	var look: float = 0.0
	## What the piece is, for a user that carries more than one thing (alloying: the ingredient's
	## index in its mix). Smelting leaves it at -1 (coal).
	var kind: int = -1
	# Contact with the blade this step (for friction): its normal (world) and how far the blade
	# pushed the piece out in all, over every solver pass.
	var contact_n := Vector2.ZERO
	var contact_depth: float = 0.0


var cfg: SmeltingConfig
var rng := RandomNumberGenerator.new()

# --- The blade ----------------------------------------------------------------------------------

## Middle of the blade's floor, in firebox units.
var pos := Vector2.ZERO
var vel := Vector2.ZERO
## Acceleration of the blade over the last step (what jostles the coal).
var accel := Vector2.ZERO
## Tilt in radians: 0 level, positive tip down (towards pouring), negative tip up.
var angle: float = 0.0
## Which way the tip points on screen: -1 left of the handle (Stalker, Dec 15 R4: both the smelting
## and the alloying shovel face left), +1 right.
var facing: float = -1.0
var spin: float = 0.0
## Where the player is holding it (the mouse), in firebox units.
var target := Vector2.ZERO
## The tilt the player holds (mouse wheel), within the limits.
var hold_angle: float = 0.0
## 0 not tipping; 1 turning out to the dump angle; 2 holding there; 3 turning back.
var dump_phase: int = 0
var dump_hold_left: float = 0.0

# Set by the minigame from the config. The same for every grade (Stalker, Dec 15: no shovel moves
# left and right by itself); grade changes only the blade's size (set_size()).
## Static grip of coal on the blade (and on other coal on it).
var grip: float = 0.75
## How strongly the blade's acceleration pitches it (turns it about its middle; never sideways).
var wobble: float = 1.0
## The blade's size against the best shovel's (1.0): length, heel and lip all scale with it, and
## the view draws the painting at the same scale (set_size()).
var size: float = 1.0
## The blade's measurements at this size, in firebox units (the config's best-shovel values x size).
var blade_length: float = 40.0
var heel_height: float = 12.0
var lip_length: float = 8.0
var lip_height: float = 4.0
var tilt_down_limit: float = deg_to_rad(24.0)
var tilt_up_limit: float = deg_to_rad(20.0)

# --- Pieces -------------------------------------------------------------------------------------

## On the blade and falling.
var pieces: Array[Piece] = []

# --- World layout (firebox units) ---------------------------------------------------------------

## The bed's width (pieces crossing the grate between 0 and this go into the bed).
var bed_width: float = 100.0
## The coal pile.
var pile_rect := Rect2(-88, 30, 64, 40)
## The workshop floor: pieces falling past this go back to the pile.
var floor_y: float = 70.0
## Top of the coal or ash in the bed at x (the firebox's surface_y), set by the minigame: over the
## bed the blade is held clear of it.
var bed_top: Callable

# --- Events from the last step(s), collected by the minigame ------------------------------------

## Pieces that fell into the bed since the minigame last collected them.
var into_bed: Array[Piece] = []
## Pieces that fell outside the bed (back to the pile).
var to_pile: Array[Piece] = []

## Touching pairs of pieces this step: (index, index, depth).
var _pairs: Array[Vector3] = []
var _pair_index := {}
var _prev_pos := Vector2.ZERO
var _prev_angle: float = 0.0
## Pieces that left the blade in the step under way (they only start landing the next step).
var _left_now: Array[Piece] = []


func _init(p_cfg: SmeltingConfig, seed: int) -> void:
	cfg = p_cfg
	rng.seed = seed
	set_size(1.0)
	tilt_down_limit = deg_to_rad(cfg.shovel_tilt_down_limit_degrees)
	tilt_up_limit = deg_to_rad(cfg.shovel_tilt_up_limit_degrees)
	bed_width = cfg.firebox_width
	pile_rect = cfg.coal_pile_rect
	floor_y = pile_rect.end.y
	pos = Vector2(pile_rect.get_center().x, pile_rect.position.y - blade_length * 0.2)
	target = pos
	_prev_pos = pos


## Scales the blade (Stalker, Dec 15: better shovels are larger and carry more): `s` 1.0 is the
## best shovel, as configured. Call before any coal is on it.
func set_size(s: float) -> void:
	size = maxf(s, 0.1)
	blade_length = cfg.shovel_blade_length * size
	heel_height = cfg.shovel_heel_height * size
	lip_length = cfg.shovel_lip_length * size
	lip_height = cfg.shovel_lip_height * size


# --- Readouts -----------------------------------------------------------------------------------

func half_length() -> float:
	return blade_length * 0.5


## Unit vector along the blade towards the tip.
func along() -> Vector2:
	return _along(angle)


## Unit vector up out of the blade's floor.
func up() -> Vector2:
	return _up(angle)


## Along the blade at tilt `a`: towards the tip, which is to the left (facing -1) or the right. A
## positive tilt always takes the tip down.
func _along(a: float) -> Vector2:
	return Vector2(facing * cos(a), sin(a))


## Up out of the floor at tilt `a` (perpendicular to _along(a), pointing up when level).
func _up(a: float) -> Vector2:
	return Vector2(facing * sin(a), -cos(a))


## The tip of the blade (the top of its lip), in firebox units.
func tip() -> Vector2:
	return pos + along() * half_length() + up() * lip_height


## The heel (bottom of the heel wall).
func heel() -> Vector2:
	return pos - along() * half_length()


## A point in the blade's own frame (u along to the tip, v up from the floor) in firebox units.
func to_world(u: float, v: float) -> Vector2:
	return pos + along() * u + up() * v


## Coal on the blade, in lumps.
func load_fuel() -> float:
	var f := 0.0
	for p in pieces:
		if p.on_blade:
			f += p.fuel
	return f


func load_count() -> int:
	var n := 0
	for p in pieces:
		if p.on_blade:
			n += 1
	return n


func is_empty() -> bool:
	return load_count() == 0


func tipping() -> bool:
	return dump_phase != 0


## True while the blade is in the coal pile (scooping reaches it).
func in_pile() -> bool:
	return pile_rect.grow(blade_length * 0.25).has_point(pos)


## Where coal poured from the tip would come down, roughly: the tip's x part-way through a tip-out
## (the bots aim with it; the view draws a dashed line from the tip).
func pour_x() -> float:
	return pos.x + facing * half_length() * cos(deg_to_rad(cfg.shovel_pour_angle_degrees))


# --- Control ------------------------------------------------------------------------------------

## Where the player holds the shovel (the mouse, in firebox units). Over the bed the blade stays in
## the fire bed's chamber, under the shelf the crucible stands on and clear of the coal (`bed_top`
## below); either side of the furnace those limits slope away, so a straight move from the pile into
## the bed is a smooth one rather than a jump at the furnace's edge.
func move_to(p: Vector2) -> void:
	# Guess: the blade comes in through the furnace's side (the stoking door). Facing right, its tip
	# never goes past the far wall. Facing left (R4), the tip leads back towards the pile, so the heel
	# may stand out past the right wall by part of the blade: enough for the tip to pour coal right
	# up to that wall.
	var x_max := bed_width - half_length() - 1.0 if facing > 0.0 else bed_width + half_length() * 0.65
	var x := clampf(p.x, pile_rect.position.x - 10.0, x_max)
	var y := clampf(p.y, -70.0, floor_y - 4.0)
	var outside := maxf(-x, x - bed_width)
	var hi := heel_height + 2.0 - 2.0 * maxf(outside, 0.0)
	var lo := INF
	if bed_top.is_valid():
		var sx := clampf(x, 0.0, bed_width)
		lo = float(bed_top.call(sx)) - cfg.shovel_bed_clearance + 2.0 * maxf(outside, 0.0)
	y = clampf(y, hi, maxf(lo, hi))
	target = Vector2(x, y)


## Turns the held tilt by `steps` wheel notches (positive tips the blade down), within the limits.
func turn(steps: float) -> void:
	hold_angle = clampf(hold_angle + deg_to_rad(cfg.shovel_tilt_step_degrees) * steps, -tilt_up_limit, tilt_down_limit)


## Starts a tip-out: the blade turns past its limit to the dump angle, holds, and comes back.
func start_tip() -> void:
	if dump_phase == 0 or dump_phase == 3:
		dump_phase = 1


## A fresh coal piece dropped onto the blade from just above it, where the load is lowest.
## `radius` > 0 sets the piece's size directly (alloying's grains); otherwise it is the coal's size
## for its fuel. `fuel_lumps` is also the piece's weight when pieces push each other apart.
func scoop_piece(fuel_lumps: float, radius: float = -1.0) -> Piece:
	var p := Piece.new()
	p.fuel = fuel_lumps
	p.r = radius if radius > 0.0 else SmeltingFirebox.radius_for(fuel_lumps, cfg.coal_radius_per_lump)
	p.look = rng.randf()
	var half := half_length()
	var lo := -half + p.r + 0.3
	var hi := half - p.r
	var best_u := (lo + hi) * 0.5
	var best_top := INF
	var slots := 11
	var jitter := rng.randf_range(-0.3, 0.3)
	for i in slots:
		# From the heel forwards, so a tie fills the back of the blade first.
		var u := lerpf(lo, hi, clampf((i + 0.5 + jitter) / slots, 0.0, 1.0)) if hi > lo else (lo + hi) * 0.5
		# Lowest spot wins, leaning to the heel: a heap towards the tip is the first to go.
		var score := _rest_height(u, p.r) + 0.15 * (u - lo)
		if score < best_top - 0.5:
			best_top = score
			best_u = u
	p.pos = to_world(best_u, _rest_height(best_u, p.r) + 0.6)
	p.prev = p.pos
	p.vel = vel
	pieces.append(p)
	return p


## Height (blade frame) at which a piece of radius `r` dropped at `u` would come to rest on the
## floor or on the coal already there (its centre).
func _rest_height(u: float, r: float) -> float:
	var top := r
	for q in pieces:
		if not q.on_blade:
			continue
		var d := q.pos - pos
		var du := d.dot(along()) - u
		var reach := q.r + r
		if absf(du) < reach:
			top = maxf(top, d.dot(up()) + sqrt(reach * reach - du * du))
	return top


# --- Simulation ---------------------------------------------------------------------------------

## One fixed physics step.
func step(h: float) -> void:
	_prev_pos = pos
	_prev_angle = angle
	_move_blade(h)
	var g := cfg.shovel_gravity
	for p in pieces:
		p.prev = p.pos
		p.vel.y += g * h
		p.vel *= maxf(0.0, 1.0 - cfg.shovel_air_damping * h)
		p.pos += p.vel * h
		p.contact_depth = 0.0
	_pairs.clear()
	_pair_index.clear()
	for it in maxi(cfg.solver_iterations, 1):
		_collide_pieces()
		for p in pieces:
			if p.on_blade:
				_collide_blade(p)
	_coal_friction()
	for p in pieces:
		if p.on_blade:
			_blade_friction(p)
	for p in pieces:
		p.vel = (p.pos - p.prev) / h
		if p.vel.length() > cfg.shovel_piece_max_speed:
			p.vel = p.vel.normalized() * cfg.shovel_piece_max_speed
	_leave_and_land()


func _move_blade(h: float) -> void:
	# Position: a critically damped spring towards the mouse, with a top acceleration and speed.
	# Critically damped, it never swings past the mouse and back: the blade goes where the mouse
	# puts it, only a little behind, and never moves left or right by itself (Stalker, Dec 15).
	var w := cfg.shovel_follow_rate
	var a := (target - pos) * w * w - vel * 2.0 * w
	if a.length() > cfg.shovel_max_accel:
		a = a.normalized() * cfg.shovel_max_accel
	var v := vel + a * h
	if v.length() > cfg.shovel_max_speed:
		v = v.normalized() * cfg.shovel_max_speed
	accel = (v - vel) / h
	vel = v
	pos += vel * h

	# Tilt.
	var turn_speed := deg_to_rad(cfg.shovel_tip_speed_degrees)
	var dump := deg_to_rad(cfg.shovel_dump_angle_degrees)
	match dump_phase:
		1:
			angle = minf(dump, angle + turn_speed * h)
			spin = turn_speed
			if angle >= dump - 0.0001:
				dump_phase = 2
				dump_hold_left = cfg.shovel_dump_hold_seconds
				spin = 0.0
		2:
			dump_hold_left -= h
			spin = 0.0
			if dump_hold_left <= 0.0:
				dump_phase = 3
		3:
			var back := clampf(hold_angle, -tilt_up_limit, tilt_down_limit)
			angle = maxf(back, angle - turn_speed * h)
			spin = -turn_speed
			if angle <= tilt_down_limit + 0.0001:
				dump_phase = 0
				spin = 0.0
		_:
			# An angular spring towards the held tilt; the blade's own acceleration pitches it
			# (pushing right lifts the tip, stopping hard drops it). Never past the limits.
			var k := cfg.shovel_tilt_rate
			var alpha := (hold_angle - angle) * k * k - spin * 2.0 * cfg.shovel_tilt_damping * k
			# The pitch is NOT mirrored with `facing` (R4): pushing right always lifts the tip. Facing
			# left, the carry from the coal pile to the bed is heel first, and a start then lifts the
			# tip while the coal slides towards it, a stop drops it while the coal presses into the
			# heel: as forgiving as the old tip-first carry. (Mirrored, a calm heel-first start tipped
			# coal off the tip.)
			alpha += -accel.x / maxf(cfg.shovel_gravity, 1.0) * wobble * k * k
			spin += alpha * h
			angle += spin * h
			if angle > tilt_down_limit:
				angle = tilt_down_limit
				spin = minf(spin, 0.0)
			elif angle < -tilt_up_limit:
				angle = -tilt_up_limit
				spin = maxf(spin, 0.0)


## The blade's profile in its own frame (u along, v up): heel wall top, heel, start of the lip,
## lip top. Segments between consecutive points; the inside is on the left going along them.
func _profile() -> PackedVector2Array:
	var half := half_length()
	return PackedVector2Array([
		Vector2(-half, heel_height),
		Vector2(-half, 0.0),
		Vector2(half - lip_length, 0.0),
		Vector2(half, lip_height),
	])


func _collide_blade(p: Piece) -> void:
	var t := along()
	var n := up()
	var d := p.pos - pos
	var c := Vector2(d.dot(t), d.dot(n))
	var prof := _profile()
	for i in prof.size() - 1:
		var a := prof[i]
		var b := prof[i + 1]
		var ab := b - a
		# Inward normal: the segment direction turned towards the inside (left of a->b in u/v).
		var inward := Vector2(-ab.y, ab.x).normalized()
		if (c - a).dot(inward) < -p.r * 0.5:
			continue   # behind this part of the blade: not touching it from the inside
		var k := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var q := a + ab * k
		var off := c - q
		var dist := off.length()
		if dist >= p.r:
			continue
		var push_dir := off / dist if dist > 0.0001 else inward
		if push_dir.dot(inward) < 0.0:
			push_dir = inward
		var depth := p.r - dist
		c += push_dir * depth
		# The grip goes by how hard the blade pushed back over the whole step (all solver passes),
		# so coal pressed down by coal heaped on it grips harder, as it should.
		var world_n := t * push_dir.x + n * push_dir.y
		if p.contact_depth <= 0.0:
			p.contact_n = world_n
		elif depth > 0.0:
			p.contact_n = (p.contact_n * p.contact_depth + world_n * depth).normalized()
		p.contact_depth += depth
	p.pos = pos + t * c.x + n * c.y


## Coulomb-like grip on the blade: compare where the piece is now in the blade's frame with where it
## was in the blade's frame a step ago. A slide smaller than grip x how deep the floor had to push it
## out is cancelled (it moves with the blade); a bigger slide is slowed by that much.
func _blade_friction(p: Piece) -> void:
	if p.contact_depth <= 0.0:
		return
	var t0 := _along(_prev_angle)
	var n0 := _up(_prev_angle)
	var d0 := p.prev - _prev_pos
	var c0 := Vector2(d0.dot(t0), d0.dot(n0))
	var t := along()
	var n := up()
	var d := p.pos - pos
	var c1 := Vector2(d.dot(t), d.dot(n))
	var slide_local := c1 - c0
	var slide := t * slide_local.x + n * slide_local.y
	var nrm := p.contact_n
	var tangential := slide - nrm * slide.dot(nrm)
	var tl := tangential.length()
	if tl <= 0.0:
		return
	var limit := grip * p.contact_depth
	if tl <= limit:
		p.pos -= tangential
	else:
		p.pos -= tangential * (cfg.shovel_slide_friction * limit / tl)


## Pushes overlapping pieces on the blade apart.
func _collide_pieces() -> void:
	for i in pieces.size():
		var a := pieces[i]
		if not a.on_blade:
			continue
		for j in range(i + 1, pieces.size()):
			var b := pieces[j]
			if not b.on_blade:
				continue
			var d := b.pos - a.pos
			var dist := d.length()
			var min_d := a.r + b.r
			if dist >= min_d or dist <= 0.0001:
				continue
			var nrm := d / dist
			var depth := min_d - dist
			var wa := b.fuel / (a.fuel + b.fuel)
			a.pos -= nrm * depth * wa
			b.pos += nrm * depth * (1.0 - wa)
			# Note each touching pair and how far they were pushed apart in all this step (the grip
			# between them goes by it, _coal_friction()).
			var key := i * 4096 + j
			if _pair_index.has(key):
				var k: int = _pair_index[key]
				_pairs[k].z += depth
			else:
				_pair_index[key] = _pairs.size()
				_pairs.append(Vector3(i, j, depth))


## Coal on coal grips too: cancel the sideways slip between two touching pieces while it is less
## than the grip times how hard they pressed together; slow it once they slide.
func _coal_friction() -> void:
	var mu := grip * cfg.shovel_coal_on_coal_grip
	for pr in _pairs:
		var a := pieces[int(pr.x)]
		var b := pieces[int(pr.y)]
		var d := b.pos - a.pos
		var dist := d.length()
		if dist <= 0.0001 or dist > a.r + b.r + 0.5:
			continue
		var nrm := d / dist
		var rel := (b.pos - b.prev) - (a.pos - a.prev)
		var tang := rel - nrm * rel.dot(nrm)
		var tl := tang.length()
		if tl <= 0.0:
			continue
		var limit := mu * pr.z
		var cut := tang if tl <= limit else tang * (cfg.shovel_slide_friction * limit / tl)
		var wa := b.fuel / (a.fuel + b.fuel)
		a.pos += cut * wa
		b.pos -= cut * (1.0 - wa)


## Pieces that have left the blade's profile fall; falling pieces land (_land_falling()).
func _leave_and_land() -> void:
	var half := half_length()
	var t := along()
	var n := up()
	_left_now.clear()
	for p in pieces:
		if p.on_blade:
			var d := p.pos - pos
			var u := d.dot(t)
			var v := d.dot(n)
			var off_tip := u > half + p.r * 0.5
			var over_heel := u < -half - p.r * 0.5
			var below := v < -p.r
			var flung := v > heel_height + cfg.shovel_spill_height
			if off_tip or over_heel or below or flung:
				p.on_blade = false
				_left_now.append(p)
	_land_falling()


## Falling pieces land in the bed, on the pile or on the floor (smelting's world; alloying's shovel
## overrides this with its cups, bin and supplies).
func _land_falling() -> void:
	for i in range(pieces.size() - 1, -1, -1):
		var p := pieces[i]
		if p.on_blade or _left_now.has(p):
			continue   # (one that left the blade this step starts falling next step)
		# Falling. Beside the furnace below the grate, the furnace wall keeps it out of the bed.
		if p.prev.y > 0.0 and (p.prev.x < 0.0 or p.prev.x > bed_width) and p.pos.x >= 0.0 and p.pos.x <= bed_width:
			p.pos.x = -p.r if p.prev.x < 0.0 else bed_width + p.r
			p.vel.x = 0.0
		# The walls keep coal thrown about inside the bed chamber in it (the shovel's way in, the
		# stoking door, is only as big as the blade).
		if p.pos.y >= 0.0 and p.prev.x >= 0.0 and p.prev.x <= bed_width and (p.pos.x < 0.0 or p.pos.x > bed_width):
			p.pos.x = clampf(p.pos.x, 0.0, bed_width)
			p.vel.x = 0.0
		if p.pos.y >= 0.0 and p.pos.x >= 0.0 and p.pos.x <= bed_width:
			into_bed.append(p)
			pieces.remove_at(i)
		elif p.pos.y >= floor_y or (p.pos.y >= pile_rect.position.y and p.pos.x >= pile_rect.position.x and p.pos.x <= pile_rect.end.x):
			to_pile.append(p)
			pieces.remove_at(i)
