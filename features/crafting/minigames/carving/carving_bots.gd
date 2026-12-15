class_name CarvingBots
## Scripted players for the carving minigame, used by the tests and for tuning. Each returns a
## Callable for CraftBench.play(game, player): called as player.call(game, dt) before every step,
## acting only through the minigame's own actions (select_tool, set_pose, saw_grab, saw_stroke,
## file_grab, file_stroke, hold_hammer, release_hammer, take_spare, finish).
##
##   perfect()    saws the waste off just outside the outline (the cut runs its kerf's width plus
##                bot_saw_margin_cells from it), then files the rest down to the line. Takes a
##                spare whenever a tool breaks.
##   chiseller()  the same, but knocks the band down with chisel chips before filing
##   typical()    human-like: leaves more room when sawing, places tools a little off, pauses
##                between moves and stops filing a little early (sizes in carving.tres)
##   severer(), gouger(), idler()   deliberately bad, one per F route (cut through, cut too deep,
##                timeout)
##
## R3: the work has two faces. Every player carves the side face, turns the work (turn_to) and
## carves the top face the same way, then finishes; finish() is called again to hand the piece
## in from the review. Each op carries the face it belongs to and the runner turns to it first.


## The outline as two polylines (top and bottom), with each segment's outward normal.
## [{"a": Vector2, "b": Vector2, "n": Vector2}]
static func outline_segments(block: CarvingBlock) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cy := block.centre_y()
	var p := block.profile
	for k in p.size() - 1:
		var ta := Vector2(p[k].x, cy - p[k].y)
		var tb := Vector2(p[k + 1].x, cy - p[k + 1].y)
		var d := (tb - ta).normalized()
		out.append({"a": ta, "b": tb, "n": Vector2(d.y, -d.x), "side": -1})
	for k in p.size() - 1:
		var ba := Vector2(p[k].x, cy + p[k].y)
		var bb := Vector2(p[k + 1].x, cy + p[k + 1].y)
		var d := (bb - ba).normalized()
		out.append({"a": ba, "b": bb, "n": Vector2(-d.y, d.x), "side": 1})
	return out


static func _intersect(p1: Vector2, d1: Vector2, p2: Vector2, d2: Vector2) -> Vector2:
	var denom := d1.cross(d2)
	if absf(denom) < 0.00001:
		return p1
	var t := (p2 - p1).cross(d2) / denom
	return p1 + d1 * t


## Saw cuts that free all the waste: one along each side's outline, offset outward by `margin`,
## and one across each end. [{"from", "to"}]
static func saw_cuts(block: CarvingBlock, margin: float) -> Array[Dictionary]:
	var cuts: Array[Dictionary] = []
	var p := block.profile
	var x0 := p[0].x - margin
	var x1 := p[p.size() - 1].x + margin
	cuts.append({"from": Vector2(x0, -4.0), "to": Vector2(x0, block.h + 4.0)})
	cuts.append({"from": Vector2(x1, block.h + 4.0), "to": Vector2(x1, -4.0)})
	var segs := outline_segments(block)
	var n_side := p.size() - 1
	for side in 2:
		var lines: Array[Dictionary] = []
		for k in n_side:
			var s: Dictionary = segs[side * n_side + k]
			lines.append({"p": s.a + s.n * margin, "d": (s.b - s.a).normalized()})
		var verts: Array[Vector2] = []
		var first: Dictionary = lines[0]
		verts.append(_intersect(first.p, first.d, Vector2(x0 - 2.0, 0.0), Vector2(0, 1)))
		for k in n_side - 1:
			verts.append(_intersect(lines[k].p, lines[k].d, lines[k + 1].p, lines[k + 1].d))
		var last: Dictionary = lines[n_side - 1]
		verts.append(_intersect(last.p, last.d, Vector2(x1 + 2.0, 0.0), Vector2(0, 1)))
		for k in verts.size() - 1:
			cuts.append({"from": verts[k], "to": verts[k + 1]})
	return cuts


## File placements that cover the outline: face centred just outside each segment (and both
## ends), stepped along it. [{"centre", "angle", "n"}]
static func file_spots(block: CarvingBlock, length: float, thickness: float, gap: float = 0.03) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var segs := outline_segments(block)
	var p := block.profile
	var cy := block.centre_y()
	segs.append({"a": Vector2(p[0].x, cy - p[0].y), "b": Vector2(p[0].x, cy + p[0].y), "n": Vector2(-1, 0)})
	var e := p[p.size() - 1]
	segs.append({"a": Vector2(e.x, cy - e.y), "b": Vector2(e.x, cy + e.y), "n": Vector2(1, 0)})
	for s in segs:
		var a: Vector2 = s.a
		var b: Vector2 = s.b
		var d := (b - a).normalized()
		var seg_len := a.distance_to(b)
		var steps := maxi(1, ceili((seg_len - length * 0.3) / (length * 0.7)))
		for k in steps + 1:
			var t := clampf(length * 0.5 + (seg_len - length) * (float(k) / maxf(1.0, steps)), 0.0, seg_len) if seg_len > length else seg_len * 0.5
			var c := a + d * t + (s.n as Vector2) * (thickness * 0.5 + gap)
			spots.append({"centre": c, "angle": d.angle(), "n": s.n})
	return spots


## Chisel placements for knocking the band down: edge just outside the outline, pointing along
## it, chip kept `gap` off the line. [{"edge", "angle"}]
static func chip_spots(block: CarvingBlock, chip_len: float, half_width: float, gap: float, spacing: float = 0.5) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for s in outline_segments(block):
		var a: Vector2 = s.a
		var b: Vector2 = s.b
		var d := (b - a).normalized()
		var seg_len := a.distance_to(b)
		var t := 0.0
		while t < seg_len:
			spots.append({"edge": a + d * t + (s.n as Vector2) * (half_width + gap), "angle": d.angle()})
			t += chip_len * spacing
	return spots


# --- Driving one plan ---------------------------------------------------------------------------------

## A player that works through `ops` in order: [{"kind": "saw"|"file"|"chip"|"finish", "face", ...}].
## `noise` (optional) is called as noise.call(op) once per op before it starts and may change it.
static func _runner(build: Callable, file_give_up: float = 1.0, think: Callable = Callable(), lag: float = 0.0) -> Callable:
	var st := {"ops": [], "i": 0, "phase": "start", "wait": 0.0, "built": false, "t": 0.0, "start_waste": 0.0, "dir": 1.0}
	return func(game: CarvingMinigame, dt: float) -> void:
		if not st.built:
			st.ops = build.call(game)
			st.built = true
		if st.wait > 0.0:
			st.wait -= dt
			return
		if st.i >= st.ops.size():
			game.finish()
			return
		var op: Dictionary = st.ops[st.i]
		if op.has("face") and game.face != int(op.face) and not game.engaged and not game.hammer.charging:
			game.turn_to(int(op.face))
			st.wait = game.cfg.bot_move_seconds
			return
		var next := func() -> void:
			st.i += 1
			st.phase = "start"
			st.wait = game.cfg.bot_move_seconds + (think.call() if think.is_valid() and op.kind == "saw" else 0.0)
		match op.kind:
			"saw":
				if game.role != CarvingMinigame.SAW:
					game.select_tool(CarvingMinigame.SAW)
				if not game.tool_ready(CarvingMinigame.SAW):
					game.take_spare(CarvingMinigame.SAW)
					st.phase = "start"
					return
				var dir: Vector2 = (op.to - op.from).normalized()
				var total: float = (op.from as Vector2).distance_to(op.to)
				if not game.engaged:
					# (Re)start the cut from wherever it got to (after a broken saw, at its front).
					var done: float = op.get("done", 0.0)
					if done >= total - 0.01:
						next.call()
						return
					game.set_pose(op.from + dir * done - _counter(game, lag), dir.angle())
					game.saw_grab()
					op["base"] = done
					return
				var left: float = total - (op.base + game.kerf_length)
				op["done"] = op.base + game.kerf_length
				if left <= 0.01:
					game.saw_release()
					next.call()
					return
				var stroke: float = game.cfg.stroke_speed_max * dt
				# Never run the kerf past the end of the planned cut.
				var bite: float = game.saw_bite()
				if bite > 0.0:
					stroke = minf(stroke, left / bite + 0.0001) if game._material_near(game.saw_front() + dir * 0.5, game.saw_half_width()) else minf(stroke, left + 0.0001)
				st.dir = -st.dir
				game.saw_stroke(stroke * st.dir)
			"file":
				if game.role != CarvingMinigame.FILE:
					game.select_tool(CarvingMinigame.FILE)
				if not game.tool_ready(CarvingMinigame.FILE):
					game.take_spare(CarvingMinigame.FILE)
					return
				if not game.engaged:
					game.set_pose(op.centre - _counter(game, lag), op.angle)
					var m: Dictionary = game.file_face_material()
					if m.waste <= 0.05 and not op.has("min_time"):
						next.call()
						return
					st.start_waste = m.waste
					st.t = 0.0
					game.file_grab()
					return
				var mat: Dictionary = game.file_face_material()
				st.t += dt
				var min_time: float = op.get("min_time", 0.0)
				if (st.t >= min_time and mat.waste <= maxf(0.05, st.start_waste * (1.0 - file_give_up))) or st.t > maxf(10.0, min_time):
					game.file_release()
					next.call()
					return
				st.dir = -st.dir
				game.file_stroke(game.cfg.stroke_speed_max * dt * st.dir)
			"chip":
				if game.role != CarvingMinigame.CHISEL:
					game.select_tool(CarvingMinigame.CHISEL)
				if not game.tool_ready(CarvingMinigame.CHISEL):
					game.take_spare(CarvingMinigame.CHISEL)
					return
				if not game.hammer.charging:
					if st.phase == "struck":
						next.call()
						return
					game.set_pose(op.edge - _counter(game, lag), op.angle)
					game.hold_hammer()
					return
				# Keep steering against the sway while the hammer winds up.
				game.set_pose(op.edge - _counter(game, lag), op.angle)
				var target: float = op.get("charge", game.hammer.sweet_centre)
				if game.hammer.charge + dt / maxf(0.01, game.hammer.fill_seconds) > target:
					game.release_hammer()
					st.phase = "struck"
			"finish":
				game.finish()


static func _saw_ops(game: CarvingMinigame, margin: float, f: int = 0) -> Array:
	var ops: Array = []
	for c in saw_cuts(game.faces[f], game.saw_half_width() + margin):
		ops.append({"kind": "saw", "from": c.from, "to": c.to, "face": f})
	return ops


static func _file_ops(game: CarvingMinigame, f: int = 0) -> Array:
	var ops: Array = []
	var block: CarvingBlock = game.faces[f]
	for s in file_spots(block, game.cfg.file_length_cells, game.cfg.file_thickness_cells):
		# Slide the face off the line wherever it would touch the shape (corners).
		var c: Vector2 = s.centre
		var d := Vector2.from_angle(s.angle)
		for k in 8:
			var m := block.face_material(c, d, game.cfg.file_length_cells, game.cfg.file_thickness_cells)
			if m.target <= 0.0 and _face_clear_of_target(block, game, c, d):
				break
			c += (s.n as Vector2) * 0.25
		ops.append({"kind": "file", "centre": c, "angle": s.angle, "face": f})
	return ops


static func _face_clear_of_target(block: CarvingBlock, game: CarvingMinigame, c: Vector2, d: Vector2) -> bool:
	for cell in block.face_cells(c, d, game.cfg.file_length_cells, game.cfg.file_thickness_cells):
		if block.is_target(cell.x, cell.y):
			return false
	return true


static func perfect() -> Callable:
	return _runner(func(game: CarvingMinigame) -> Array:
		var ops: Array = []
		for f in 2:
			ops.append_array(_saw_ops(game, game.cfg.bot_saw_margin_cells, f))
			ops.append_array(_file_ops(game, f))
		ops.append({"kind": "finish"})
		return ops)


static func chiseller() -> Callable:
	return _runner(func(game: CarvingMinigame) -> Array:
		var ops: Array = []
		for f in 2:
			ops.append_array(_saw_ops(game, game.cfg.bot_saw_margin_cells + 2.5, f))
			for s in chip_spots(game.faces[f], game.chip_length(), game.cfg.chip_half_width, 0.6):
				ops.append({"kind": "chip", "edge": s.edge, "angle": s.angle, "face": f})
			ops.append_array(_file_ops(game, f))
		ops.append({"kind": "finish"})
		return ops)


static func typical(seed_value: int = 1) -> Callable:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cfg := load("res://data/config/crafting/carving.tres") as CarvingConfig
	var think := func() -> float:
		return maxf(0.0, rng.randfn(cfg.typical_think_seconds, cfg.typical_think_seconds * 0.3))
	return _runner(func(game: CarvingMinigame) -> Array:
		var gcfg := game.cfg
		var all: Array = []
		for f in 2:
			var ops := _saw_ops(game, gcfg.bot_saw_margin_cells + gcfg.typical_extra_margin_cells, f)
			ops = ops.duplicate(true)
			for op in ops:
				var dir: Vector2 = (op.to - op.from).normalized()
				var off := dir.orthogonal() * rng.randfn(0.0, gcfg.typical_offset_error_cells)
				var turn := deg_to_rad(rng.randfn(0.0, gcfg.typical_angle_error_degrees))
				var length: float = (op.from as Vector2).distance_to(op.to)
				op.from = (op.from as Vector2) + off
				op.to = (op.from as Vector2) + dir.rotated(turn) * length
			# Then the chisel, struck by hand: a little off the mark, released a little early or late.
			var fill := game.hammer.fill_seconds
			for s in chip_spots(game.faces[f], game.chip_length(), gcfg.chip_half_width, gcfg.typical_chip_gap_cells, gcfg.typical_chip_spacing):
				var a: float = s.angle + deg_to_rad(rng.randfn(0.0, gcfg.typical_angle_error_degrees))
				var e: Vector2 = (s.edge as Vector2) + Vector2.from_angle(s.angle).orthogonal() * rng.randfn(0.0, gcfg.typical_offset_error_cells)
				var charge := game.hammer.sweet_centre + rng.randfn(0.0, gcfg.typical_release_error_seconds / maxf(0.01, fill))
				ops.append({"kind": "chip", "edge": e, "angle": a, "charge": clampf(charge, 0.05, 1.0), "face": f})
			var files := _file_ops(game, f)
			for op in files:
				var n := Vector2.from_angle(op.angle).orthogonal()
				op.centre = (op.centre as Vector2) + n * rng.randfn(0.0, gcfg.typical_offset_error_cells)
				op.angle = float(op.angle) + deg_to_rad(rng.randfn(0.0, gcfg.typical_angle_error_degrees))
			ops.append_array(files)
			all.append_array(ops)
		all.append({"kind": "finish"})
		return all, cfg.typical_file_give_up, think, cfg.typical_sway_lag_seconds)


## Saws straight across the middle: the haft is cut in two.
static func severer() -> Callable:
	return _runner(func(game: CarvingMinigame) -> Array:
		return [{"kind": "saw", "from": Vector2(game.block.w * 0.5, -4.0), "to": Vector2(game.block.w * 0.5, game.block.h + 4.0)},
			{"kind": "finish"}])


## Saws off the side face's waste, then files hard right into the shape all round it (one face
## gouged that deep is an F whatever the other face is like).
static func gouger() -> Callable:
	return _runner(func(game: CarvingMinigame) -> Array:
		var ops := _saw_ops(game, game.cfg.bot_saw_margin_cells)
		for s in file_spots(game.faces[0], game.cfg.file_length_cells, game.cfg.file_thickness_cells, -2.6):
			ops.append({"kind": "file", "centre": s.centre, "angle": s.angle, "min_time": 2.0, "face": 0})
		ops.append({"kind": "finish"})
		return ops)


## Never touches the wood: the step times out.
static func idler() -> Callable:
	return func(_game: CarvingMinigame, _dt: float) -> void:
		pass


## The sway a player steers against: exactly now (lag 0), or as it was `lag` seconds ago.
static func _counter(game: CarvingMinigame, lag: float) -> Vector2:
	return game.sway_at(game._sway_time - lag)
