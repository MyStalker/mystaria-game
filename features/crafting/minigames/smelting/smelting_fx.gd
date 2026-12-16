class_name SmeltingFx
extends RefCounted
## The smelting forge's fire effects (docs/SMELTING_FORGE_VFX_HANDOFF.md, forge VFX v2): a heat
## glow under every hot coal, a flickering flame of its own from every burning coal, two or three
## larger shared flames bridging the gaps between coal groups, sparse embers and smoke, and the
## bellows gust. Presentation only: it reads the simulation (furnace temperature, each coal's fuel
## and place, the heat across the bed, the pump count) and never writes to it.
##
## Everything lives in firebox units (the view maps them to the screen), so a flame stays on its
## coal when the coal moves and the layout can change size. Time is the minigame clock (the view
## steps this with the change in game.elapsed()), so the Guide pause freezes the fire and the speed
## slider speeds it up, the same as the simulation. Practice and real smelting draw the same.
##
## Drawing is split by layer so the view can interleave it with its own drawing:
##   draw_glows (under the coal), draw_shared and draw_flames (over the coal), draw_embers,
##   draw_smoke, draw_gust. The divider and lip go over all of it.
##
## Reduced effects (AccessibilitySettings): one steady flame per coal, still shared flames, no
## embers, smoke or gust streak; the bellows still compress (that is play feedback).

const FLAME := 0
const EMBER := 1
const SMOKE := 2
const DUST := 3
## A puff of Morrie's moving-coal plume (pilot): born at the coal, then free in firebox space, so a
## coal dragged sideways leaves a bent, connected tongue of fire behind it.
const PLUME := 4
const PLUME_FLAG := "--fire-plume"


class Particle:
	extends RefCounted
	var kind: int = FLAME
	## Coal this flame is attached to (its pos is then relative to the coal's centre).
	var coal: Object = null
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var age: float = 0.0
	var life: float = 1.0
	var size: float = 1.0
	var spin: float = 0.0
	var rot: float = 0.0
	var phase: float = 0.0
	var tex: int = 0


class Coal:
	extends RefCounted
	## Visual catch-up: 0 just dropped, 1 fully alight.
	var ignite: float = 0.0
	## 1 while the coal is in the bed; counts down once the simulation has used it up.
	var presence: float = 1.0
	var heat: float = 0.0
	var emit: float = 0.0
	var last_pos := Vector2.ZERO
	var r: float = 4.0
	var gone: bool = false
	## How fast the coal is moving (firebox units per second), for the core's lean.
	var vel := Vector2.ZERO
	## Where the last plume puff was born, so puffs are laid along the coal's path in a fast drag.
	var emit_from := Vector2.INF


class Shared:
	extends RefCounted
	var x: float = 50.0
	var alpha: float = 0.0
	var shape: int = 0
	var phase: float = 0.0
	var period: float = 1.0
	var scale: float = 1.0


var game: SmeltingMinigame
var tuning: SmeltingFxTuning
## Set from AccessibilitySettings each step (tests set it directly).
var reduced: bool = false
## Morrie's plume pilot instead of separate flames (tuning.plume_enabled or `-- --fire-plume`).
## Reduced effects keep the steady single flame either way.
var plume: bool = false
var particles: Array[Particle] = []
## Coal piece (the simulation's object) -> Coal.
var coals := {}
var shared: Array[Shared] = []
## Airflow impulse from the last pump, 1 at the push, easing back to 0.
var wind: float = 0.0
## Seconds since the last pump's gust started (gust shows while below tuning.gust_seconds).
var gust_age: float = 1000.0
## Overall fire vigour 0..1 (shared flames and smoke follow it).
var vigour: float = 0.0
var time: float = 0.0

var _rng := RandomNumberGenerator.new()
var _pumps_seen: int = 0
var _brushed_seen: int = 0


func _init(p_game: SmeltingMinigame, p_tuning: SmeltingFxTuning = null) -> void:
	game = p_game
	tuning = p_tuning if p_tuning != null else SmeltingFxTuning.new()
	_rng.seed = (game.context.rng_seed if game.context else 0) + 9001
	_pumps_seen = game.pumps
	plume = tuning.plume_enabled or OS.get_cmdline_user_args().has(PLUME_FLAG)
	if game.firebox:
		_brushed_seen = game.firebox.grains_brushed
	for i in maxi(tuning.shared_count, 0):
		var s := Shared.new()
		s.x = 50.0
		s.shape = i % UiTokens.SMELT_FX_SHARED.size()
		s.phase = _rng.randf() * TAU
		s.period = _rng.randf_range(0.9, 1.6)
		s.scale = _rng.randf_range(0.8, 1.05)
		shared.append(s)


## How hot the furnace reads for the fire, 0 (cold) to about 1 (top of the band).
func furnace_heat() -> float:
	if game.fuel <= 0.0001:
		return 0.0
	var top := maxf(game.band_max, tuning.cold_temperature + 1.0)
	return clampf(inverse_lerp(tuning.cold_temperature, top, game.temperature), 0.0, 1.15)


## Live flame particles (for tests and the performance bound).
func count(kind: int) -> int:
	var n := 0
	for p in particles:
		if p.kind == kind:
			n += 1
	return n


func flames_on(coal: Object) -> int:
	var n := 0
	for p in particles:
		if p.kind == FLAME and p.coal == coal:
			n += 1
	return n


## Advances the effects by `dt` minigame seconds.
func step(dt: float) -> void:
	if dt <= 0.0:
		return
	dt = minf(dt, 0.1)
	time += dt
	var box := game.firebox
	if box == null:
		return
	var heat := furnace_heat()
	vigour = move_toward(vigour, clampf(heat * (0.5 + 0.5 * game.fire_strength()), 0.0, 1.0), dt * 1.5)
	# A pump: gust, airflow push, a little scatter of embers.
	if game.pumps > _pumps_seen:
		_pumps_seen = game.pumps
		wind = 1.0
		gust_age = 0.0
		if not reduced and heat > 0.0:
			_scatter_embers()
	gust_age += dt
	wind *= exp(-tuning.wind_recovery * dt)
	if wind < 0.01:
		wind = 0.0
	# The brush destroying dust kicks up a little puff.
	if box.grains_brushed > _brushed_seen:
		var n := mini(box.grains_brushed - _brushed_seen, 4)
		_brushed_seen = box.grains_brushed
		if not reduced and game.brushing:
			var head := game.brush_head()
			for i in n:
				_spawn(DUST, Vector2(head.get_center().x + _rng.randf_range(-3, 3), head.end.y - 1.0), Vector2(game.brush_facing * _rng.randf_range(4, 10), -_rng.randf_range(3, 8)), _rng.randf_range(0.5, 0.9), _rng.randf_range(2.0, 3.5))
	_track_coals(dt, heat)
	_step_shared(dt, heat)
	_step_particles(dt)
	if not reduced:
		_emit_smoke(dt, heat)


func _track_coals(dt: float, heat: float) -> void:
	var box := game.firebox
	var strips := box.heat_strips(24)
	var live := {}
	for piece in box.pieces:
		live[piece] = true
		var c: Coal = coals.get(piece)
		if c == null:
			c = Coal.new()
			coals[piece] = c
		c.ignite = minf(c.ignite + dt / maxf(tuning.ignite_seconds, 0.01), 1.0)
		var v := (piece.pos - c.last_pos) / dt if c.last_pos != Vector2.ZERO else Vector2.ZERO
		c.vel = c.vel.lerp(v, minf(dt * 12.0, 1.0))
		c.last_pos = piece.pos
		c.r = piece.r
		var i := clampi(int(piece.pos.x / box.width * strips.size()), 0, strips.size() - 1)
		c.heat = heat * (0.45 + 0.55 * strips[i]) * c.ignite
		_emit_coal(piece, c, dt)
	for piece in coals.keys():
		if live.has(piece):
			continue
		var c: Coal = coals[piece]
		c.gone = true
		c.presence -= dt / maxf(tuning.fade_seconds, 0.01)
		c.heat *= exp(-3.0 * dt)
		if c.presence <= 0.0:
			coals.erase(piece)


func _emit_coal(piece: Object, c: Coal, dt: float) -> void:
	if c.heat <= tuning.smoulder_heat:
		# Smouldering: an occasional tiny ember, no flame.
		if not reduced and c.heat > 0.02 and _rng.randf() < dt * 0.15 and count(EMBER) < tuning.ember_cap:
			_spawn(EMBER, piece.pos + Vector2(0, -piece.r * 0.5), Vector2(_rng.randf_range(-2, 2), -_rng.randf_range(4, 8)), _rng.randf_range(0.6, 1.1), _rng.randf_range(0.8, 1.2))
		return
	var cap := tuning.reduced_flame_max_per_coal if reduced else tuning.flame_max_per_coal
	var k := clampf((c.heat - tuning.smoulder_heat) / maxf(1.0 - tuning.smoulder_heat, 0.01), 0.0, 1.0)
	if plume and not reduced:
		_emit_plume(piece, c, dt, k)
		return
	c.emit += dt * lerpf(tuning.flame_rate_min, tuning.flame_rate_max, k) * (1.0 + wind)
	while c.emit >= 1.0:
		c.emit -= 1.0
		if flames_on(piece) >= cap:
			c.emit = 0.0
			break
		var p := Particle.new()
		p.kind = FLAME
		p.coal = piece
		p.pos = Vector2(_rng.randf_range(-0.55, 0.55) * piece.r, -piece.r * 0.35)
		p.vel = Vector2(_rng.randf_range(-1.0, 1.0), -tuning.flame_rise_speed * (0.7 + 0.6 * k))
		p.life = _rng.randf_range(tuning.flame_life_min, tuning.flame_life_max)
		if reduced:
			p.life = 1.6
			p.vel = Vector2.ZERO
			p.pos = Vector2(0, -piece.r * 0.35)
		p.size = piece.r * lerpf(tuning.flame_height_low, tuning.flame_height_high, k) * _rng.randf_range(0.8, 1.15)
		p.phase = _rng.randf() * TAU
		p.rot = _rng.randf_range(-0.12, 0.12)
		particles.append(p)
	# Hot coals now and then throw a spark.
	if not reduced and _rng.randf() < dt * tuning.ember_rate_per_coal * k and count(EMBER) < tuning.ember_cap:
		_spawn(EMBER, piece.pos + Vector2(_rng.randf_range(-0.5, 0.5) * piece.r, -piece.r), Vector2(_rng.randf_range(-3, 3), -_rng.randf_range(10, 20)), _rng.randf_range(0.8, 1.6), _rng.randf_range(0.9, 1.5))


## Lays plume puffs along the coal's path since the last step (so a fast drag stays connected).
func _emit_plume(piece: Object, c: Coal, dt: float, k: float) -> void:
	var top: Vector2 = piece.pos + Vector2(0, -piece.r * 0.45)
	if c.emit_from == Vector2.INF:
		c.emit_from = top
	var flare := 1.0 + tuning.plume_gust_flare * wind
	c.emit += dt * tuning.plume_rate * (0.45 + 0.55 * k) * flare
	# Extra puffs when the coal has moved further than half a radius since the last one.
	var travel := c.emit_from.distance_to(top)
	c.emit = maxf(c.emit, minf(travel / maxf(piece.r * 0.5, 0.5), 12.0))
	var n := int(c.emit)
	c.emit -= n
	var have := 0
	for p in particles:
		if p.kind == PLUME and p.coal == piece:
			have += 1
	for i in n:
		if have >= tuning.plume_max_per_coal:
			break
		have += 1
		var f := (i + 1.0) / n
		var p := Particle.new()
		p.kind = PLUME
		p.coal = piece
		p.pos = c.emit_from.lerp(top, f) + Vector2(_rng.randf_range(-0.4, 0.4) * piece.r, 0.0)
		p.vel = Vector2(_rng.randf_range(-1.5, 1.5), -tuning.plume_rise * (0.75 + 0.5 * k))
		p.life = _rng.randf_range(tuning.plume_life_min, tuning.plume_life_max)
		# Older puffs were born a moment earlier: age them so the trail is ordered along the path.
		p.age = (1.0 - f) * dt
		p.size = piece.r * tuning.plume_size * (0.7 + 0.3 * k) * _rng.randf_range(0.85, 1.15) * flare
		p.phase = _rng.randf() * TAU
		p.rot = _rng.randf_range(-0.1, 0.1)
		p.spin = clampf(-c.vel.x * tuning.plume_trail_lean, -0.8, 0.8)
		particles.append(p)
	c.emit_from = top
	# Sparks off the tongue, free in firebox space like the rest.
	if _rng.randf() < dt * tuning.ember_rate_per_coal * 2.0 * k * flare and count(EMBER) < tuning.ember_cap:
		_spawn(EMBER, top + Vector2(_rng.randf_range(-0.5, 0.5) * piece.r, -piece.r * 1.5), Vector2(_rng.randf_range(-3, 3) + wind * 12.0, -_rng.randf_range(12, 22)), _rng.randf_range(0.8, 1.6), _rng.randf_range(0.9, 1.5))


func _scatter_embers() -> void:
	var box := game.firebox
	var hot: Array = []
	for piece in box.pieces:
		var c: Coal = coals.get(piece)
		if c != null and c.heat > tuning.smoulder_heat:
			hot.append(piece)
	if hot.is_empty():
		return
	for i in tuning.pump_embers:
		if count(EMBER) >= tuning.ember_cap:
			break
		var piece: Object = hot[_rng.randi() % hot.size()]
		_spawn(EMBER, piece.pos + Vector2(0, -piece.r), Vector2(_rng.randf_range(18, 34), -_rng.randf_range(6, 16)), _rng.randf_range(0.6, 1.2), _rng.randf_range(0.8, 1.4))


func _emit_smoke(dt: float, heat: float) -> void:
	if game.fuel <= 0.0001 or game.firebox.pieces.is_empty():
		return
	# Sparse: a little more while the fire is low and the coal still there (a cooling bed).
	var rate := tuning.smoke_rate * (0.5 + 0.8 * (1.0 - clampf(heat, 0.0, 1.0)))
	if _rng.randf() < dt * rate and count(SMOKE) < tuning.smoke_cap:
		var piece: Object = game.firebox.pieces[_rng.randi() % game.firebox.pieces.size()]
		_spawn(SMOKE, Vector2(piece.pos.x, piece.pos.y - piece.r * 1.5), Vector2(_rng.randf_range(-1, 1), -_rng.randf_range(4, 7)), _rng.randf_range(3.0, 4.5), _rng.randf_range(8.0, 12.0))


func _spawn(kind: int, pos: Vector2, vel: Vector2, life: float, size: float) -> void:
	var p := Particle.new()
	p.kind = kind
	p.pos = pos
	p.vel = vel
	p.life = life
	p.size = size
	p.phase = _rng.randf() * TAU
	p.rot = _rng.randf() * TAU
	p.spin = _rng.randf_range(-0.6, 0.6)
	p.tex = _rng.randi()
	particles.append(p)


func _step_particles(dt: float) -> void:
	var push := wind * tuning.wind_push
	for i in range(particles.size() - 1, -1, -1):
		var p := particles[i]
		p.age += dt
		if p.age >= p.life:
			particles.remove_at(i)
			continue
		match p.kind:
			FLAME:
				if not reduced:
					p.vel.x += push * 0.9 * dt * 6.0
					p.vel.x *= exp(-2.5 * dt)
					p.pos += p.vel * dt
				var c: Coal = coals.get(p.coal)
				if c == null:
					particles.remove_at(i)
			PLUME:
				p.vel.y -= tuning.plume_buoyancy * dt
				p.vel.x += push * tuning.plume_gust_bend * dt * 4.0
				p.vel.x *= exp(-1.8 * dt)
				p.pos += p.vel * dt
				if coals.get(p.coal) == null:
					particles.remove_at(i)
			EMBER:
				p.vel.x += (push * 0.6 + sin(time * 3.0 + p.phase) * 3.0) * dt
				p.vel.y += -2.0 * dt
				p.pos += p.vel * dt
			SMOKE:
				p.vel.x = lerpf(p.vel.x, push * 0.7 + sin(time * 0.7 + p.phase) * 1.2, minf(dt * 3.0, 1.0))
				p.pos += p.vel * dt
				p.rot += p.spin * dt
			DUST:
				p.vel.y += 6.0 * dt
				p.pos += p.vel * dt


func _step_shared(dt: float, heat: float) -> void:
	var targets := shared_targets()
	for i in shared.size():
		var s := shared[i]
		var want := 0.0
		if i < targets.size():
			s.x = targets[i] if s.alpha <= 0.01 else lerpf(s.x, targets[i], minf(dt * 2.0, 1.0))
			want = clampf(vigour * 1.1, 0.0, 1.0) if heat > tuning.smoulder_heat else 0.0
		s.alpha = move_toward(s.alpha, want, dt * 1.2)


## Where the shared flames should stand (firebox x): the middle of the widest gaps between coal
## groups, then evenly across the coal if there are fewer gaps than flames.
func shared_targets() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var box := game.firebox
	if box.pieces.size() < 2 or shared.is_empty():
		return out
	var xs: Array[float] = []
	for p in box.pieces:
		xs.append(p.pos.x)
	xs.sort()
	var gaps: Array = []
	for i in xs.size() - 1:
		var g := xs[i + 1] - xs[i]
		if g >= tuning.shared_min_gap:
			gaps.append([g, (xs[i] + xs[i + 1]) * 0.5])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var n := mini(shared.size(), maxi(1, int(xs.size() / 3.0)))
	for g in gaps:
		if out.size() >= n:
			break
		out.append(g[1])
	var lo := xs[0]
	var hi := xs[xs.size() - 1]
	var k := 0
	while out.size() < n:
		out.append(lerpf(lo, hi, (k + 1.0) / (n + 1.0)))
		k += 1
	out.sort()
	return out


# --- Drawing (into the view; `to_screen` and `scale` map firebox units to the screen) ----------

func draw_glows(ci: CanvasItem, to_screen: Callable, scale: float) -> void:
	var tex := UiTheme.tex(UiTokens.SMELT_FX_GLOW)
	if tex == null:
		return
	for piece in coals.keys():
		var c: Coal = coals[piece]
		var a := clampf(c.heat, 0.0, 1.0) * tuning.glow_alpha * c.presence
		if a < 0.01:
			continue
		var flick := 1.0 if reduced else 0.9 + 0.1 * sin(time * 7.0 + piece.look * 30.0)
		var size := Vector2(c.r * 4.4, c.r * 3.0) * scale * (0.75 + 0.45 * c.heat) * flick
		var centre: Vector2 = to_screen.call(c.last_pos)
		ci.draw_texture_rect(tex, Rect2(centre - size * 0.5, size), false, Color(1, 1, 1, a))


func draw_shared(ci: CanvasItem, to_screen: Callable, scale: float, surface: Callable) -> void:
	var swept := UiTheme.tex(UiTokens.SMELT_FX_WINDSWEPT)
	for s in shared:
		if s.alpha <= 0.01:
			continue
		var tex := UiTheme.tex(UiTokens.SMELT_FX_SHARED[s.shape])
		if tex == null:
			continue
		var base: Vector2 = to_screen.call(Vector2(s.x, surface.call(s.x) + 2.0))
		var wave := 0.0 if reduced else sin(time * TAU / s.period + s.phase)
		var surge := 1.0 + 0.35 * wind
		var h := game.firebox.height * tuning.shared_height * scale * s.scale * (0.55 + 0.45 * vigour) * surge * (1.0 + 0.06 * wave)
		var a := s.alpha * tuning.shared_alpha
		var skew := 0.08 * wave + 0.45 * wind
		_draw_flame_tex(ci, tex, base, h, skew, 0.0, Color(1, 1, 1, a * (1.0 - 0.8 * wind)), 0.9 + 0.08 * sin(time * 2.3 + s.phase))
		if swept != null and wind > 0.02:
			_draw_flame_tex(ci, swept, base, h * 0.95, skew * 0.5, 0.0, Color(1, 1, 1, a * wind), 1.0)


func draw_flames(ci: CanvasItem, to_screen: Callable, scale: float) -> void:
	var tex := UiTheme.tex(UiTokens.SMELT_FX_FLAME)
	if tex == null:
		return
	if plume and not reduced:
		_draw_plume(ci, tex, to_screen, scale)
		return
	for p in particles:
		if p.kind != FLAME:
			continue
		var c: Coal = coals.get(p.coal)
		if c == null:
			continue
		var t := p.age / p.life
		var grow := pow(sin(PI * clampf(t, 0.0, 1.0)), 0.6)
		var a := 0.9 * (1.0 - t * 0.7) * c.presence
		var wobble := 0.0
		var stretch := 1.0
		if reduced:
			grow = 0.85
			a = 0.85 * c.presence
		else:
			wobble = 0.22 * sin(p.phase + time * 11.0 + t * 6.0)
			stretch = 1.0 + 0.12 * sin(p.phase * 2.0 + time * 17.0)
		var base: Vector2 = to_screen.call(c.last_pos + p.pos)
		var h := p.size * scale * grow * stretch * (1.0 + 0.4 * wind)
		_draw_flame_tex(ci, tex, base, h, wobble + 0.5 * wind, p.rot, Color(1, 1, 1, a), 1.0 / stretch)


## The plume pilot: every puff, oldest first, cooling from a near-white core through yellow and
## orange to a deep red edge as it rises; then a bright core drawn on each coal's current place, so
## the hottest part never leaves the coal however fast it is dragged.
func _draw_plume(ci: CanvasItem, tex: Texture2D, to_screen: Callable, scale: float) -> void:
	for p in particles:
		if p.kind != PLUME:
			continue
		var c: Coal = coals.get(p.coal)
		if c == null:
			continue
		var t := clampf(p.age / p.life, 0.0, 1.0)
		var col := _plume_colour(t)
		col.a *= c.presence * minf(c.heat * 2.0, 1.0)
		var grow := lerpf(1.0, 0.35, t * t) * (1.0 + 0.25 * sin(PI * minf(t * 2.0, 1.0)))
		var h := p.size * scale * grow
		var lean := clampf(p.vel.x / maxf(-p.vel.y, 6.0), -1.2, 1.2) * 0.7 + p.spin * (1.0 - 0.4 * t)
		var wobble := 0.12 * sin(p.phase + time * 9.0 + t * 5.0)
		_draw_flame_tex(ci, tex, to_screen.call(p.pos + Vector2(0, p.size * 0.35)), h, clampf(lean + wobble, -1.0, 1.0), p.rot, col, 1.8)
	var boost := tuning.plume_core_boost
	for piece in coals.keys():
		var c: Coal = coals[piece]
		var k := clampf((c.heat - tuning.smoulder_heat) / maxf(1.0 - tuning.smoulder_heat, 0.01), 0.0, 1.0)
		if k <= 0.0:
			continue
		var a := c.presence * minf(k * 2.0, 1.0)
		var flick := 1.0 + 0.08 * sin(time * 13.0 + piece.look * 40.0)
		var flare := 1.0 + tuning.plume_gust_flare * wind
		# Trails against the drag, leans with the gust.
		var lean := clampf(-c.vel.x * 0.025 + 0.6 * wind, -1.0, 1.0)
		var base: Vector2 = to_screen.call(c.last_pos + Vector2(0, -c.r * 0.1))
		var h := c.r * 2.3 * scale * (0.7 + 0.3 * k) * flick * flare
		_draw_flame_tex(ci, tex, base, h * 1.25, lean, 0.0, Color(1.15, 0.85, 0.6, 0.75 * a), 1.5)
		_draw_flame_tex(ci, tex, base, h, lean * 0.8, 0.0, Color(boost, boost * 0.95, boost * 0.85, a), 1.2)


## Plume colour by age (0 born, 1 gone): modulate above 1 lifts the flame art toward white.
static func _plume_colour(t: float) -> Color:
	if t < 0.18:
		return Color(1.75, 1.65, 1.45, 0.95)
	if t < 0.5:
		var u := (t - 0.18) / 0.32
		return Color(lerpf(1.75, 1.15, u), lerpf(1.65, 0.95, u), lerpf(1.45, 0.75, u), 0.9)
	var w := (t - 0.5) / 0.5
	return Color(lerpf(1.15, 0.95, w), lerpf(0.95, 0.4, w), lerpf(0.75, 0.25, w), 0.9 * (1.0 - w * w))


## Draws a flame texture standing on `base` (bottom centre), `h` tall, sheared by `skew` (lean),
## turned by `rot`, its width scaled by `width_k`.
func _draw_flame_tex(ci: CanvasItem, tex: Texture2D, base: Vector2, h: float, skew: float, rot: float, colour: Color, width_k: float) -> void:
	if h < 1.0:
		return
	var sz := tex.get_size()
	var k := h / sz.y
	ci.draw_set_transform_matrix(Transform2D(rot, Vector2(k * width_k, k), skew, base))
	ci.draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y), colour)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func draw_embers(ci: CanvasItem, to_screen: Callable, scale: float) -> void:
	var ember := UiTheme.tex(UiTokens.SMELT_FX_EMBER)
	for p in particles:
		if p.kind == EMBER and ember != null:
			var t := p.age / p.life
			var a := (1.0 - t) * (0.75 + 0.25 * sin(time * 20.0 + p.phase))
			var s := p.size * scale * (1.0 - 0.4 * t)
			var c: Vector2 = to_screen.call(p.pos)
			ci.draw_set_transform(c, p.rot, Vector2.ONE)
			ci.draw_texture_rect(ember, Rect2(-s * 0.5, -s * 0.6, s, s * 1.2), false, Color(1, 1, 1, a))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		elif p.kind == DUST:
			var tex := UiTheme.tex(UiTokens.SMELT_DUST[p.tex % UiTokens.SMELT_DUST.size()])
			if tex == null:
				continue
			var t := p.age / p.life
			var s := p.size * scale * (1.0 + t)
			var c: Vector2 = to_screen.call(p.pos)
			ci.draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 0.55 * (1.0 - t)))


func draw_smoke(ci: CanvasItem, to_screen: Callable, scale: float) -> void:
	var tex := UiTheme.tex(UiTokens.SMELT_FX_SMOKE)
	if tex == null:
		return
	for p in particles:
		if p.kind != SMOKE:
			continue
		var t := p.age / p.life
		var a := 0.2 * sin(PI * t)
		var s := p.size * scale * (0.6 + 1.0 * t)
		var c: Vector2 = to_screen.call(p.pos)
		ci.draw_set_transform(c, p.rot, Vector2.ONE)
		ci.draw_texture_rect(tex, Rect2(-s * 0.5, -s * 0.47, s, s * 0.94), false, Color(1, 1, 1, a))
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The pump's air gust: a streak sweeping from the bellows nozzle across the fire bed.
func draw_gust(ci: CanvasItem, from: Vector2, bed: Rect2) -> void:
	if reduced or gust_age >= tuning.gust_seconds:
		return
	var tex := UiTheme.tex(UiTokens.SMELT_FX_GUST)
	if tex == null:
		return
	var p := gust_age / tuning.gust_seconds
	var w := bed.size.x * 0.7
	var h := w * tex.get_size().y / tex.get_size().x
	var y := lerpf(from.y, bed.position.y + bed.size.y * 0.35, p)
	var x := lerpf(from.x - w * 0.35, bed.end.x - w * 0.55, p)
	ci.draw_texture_rect(tex, Rect2(x, y - h * 0.5, w, h), false, Color(1, 1, 1, 0.8 * sin(PI * p)))
