extends RefCounted
## Checks a finished layout as the player would meet it (no digging). Any finding is a broken map.
##
##   unreachable_exit    no way to the exit even for something that can leap anywhere
##   impossible_jump     the only way on needs a leap the player can't make (says which one)
##   broken_stairs       a stair whose foot, head, headroom or base is missing
##   unreachable_room    a room or corridor the player can't get into
##   trap                somewhere the player can get into but not back out of
##   level_leak          two levels of one column touch each other for walking, mining or shots
##   floating_blocks / unsettled_water   the map would start falling or flowing by itself

const W := preload("res://sim/voxel_world.gd")
const Rules := preload("res://sim/move_rules.gd")
const Nav := preload("res://sim/nav.gd")
const Shots := preload("res://sim/projectiles.gd")
const Mining := preload("res://sim/mining.gd")
const Structure := preload("res://sim/structure.gd")
const Water := preload("res://sim/water.gd")


static func check(m: Dictionary, rules: RefCounted = null) -> Dictionary:
	if rules == null:
		rules = Rules.player()
	var w: W = m.world
	var found := []
	var add := func(code: StringName, cell: Vector3i, detail: String) -> void:
		found.append({"code": code, "cell": cell, "detail": detail})

	var graph := Nav.reachable(w, m.start, rules)
	var stats := {"reachable": graph.size()}
	if not graph.has(m.exit):
		var p := Nav.path(w, m.start, m.exit, Rules.diagnostic(), rules)
		if not p.ok:
			add.call(&"unreachable_exit", m.exit, "No route from the start at all")
		else:
			for j in p.impossible:
				add.call(&"impossible_jump", j.from, describe_leap(j.from, j.to, rules))
	else:
		var p := Nav.path(w, m.start, m.exit, rules)
		stats["route_steps"] = p.steps.size() - 1
		stats["exit_needs_jump"] = not Nav.reachable(w, m.start, Rules.no_jump()).has(m.exit)
		stats["main_share"] = _main_share(m, p.steps)
		_check_traps(graph, m.exit, add)
		for r in m.rooms:
			if not graph.has(r.anchor):
				add.call(&"unreachable_room", r.anchor, r.label)
		for c in m.corridors:
			for cell: Vector3i in c.cells:
				if not graph.has(cell):
					add.call(&"unreachable_room", cell, "%s corridor" % c.kind)
					break
	for s in stairs(w):
		var why := stair_problem(w, s)
		if why != "":
			add.call(&"broken_stairs", s, why)
	stats["stacked_columns"] = _check_levels(w, graph, add)
	_check_settled(w, add)
	return {"ok": found.is_empty(), "findings": found, "stats": stats}


static func describe_leap(from: Vector3i, to: Vector3i, rules: RefCounted) -> String:
	var gap := absi(to.x - from.x) + absi(to.y - from.y) - 1
	var dz := to.z - from.z
	var parts: Array[String] = []
	if gap > rules.jump_gap:
		parts.append("clears %d tiles (player: %d)" % [gap, rules.jump_gap])
	if dz > rules.jump_rise:
		parts.append("climbs %d levels (player: %d)" % [dz, rules.jump_rise])
	if -dz > rules.drop_max:
		parts.append("drops %d levels (player: %d)" % [-dz, rules.drop_max])
	if parts.is_empty():
		parts.append("has no player move")
	return "Leap %s -> %s %s" % [from, to, ", ".join(parts)]


static func stairs(w: W) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var i := w.vox.find(W.STAIR)
	while i >= 0:
		out.append(w.cell_of(i))
		i = w.vox.find(W.STAIR, i + 1)
	return out


## Empty when the stair works in both directions.
static func stair_problem(w: W, s: Vector3i) -> String:
	var v := w.stair_vec(s)
	var d := Vector3i(v.x, v.y, 0)
	if not w.is_solid(s - W.UP):
		return "nothing under the stair"
	if not w.is_open(s + W.UP):
		return "no headroom above the stair"
	var foot := s - d
	var foot_below := foot - W.UP
	var foot_ok := (w.standable(foot) and w.get_v(foot) != W.STAIR) \
		or (w.get_v(foot_below) == W.STAIR and w.stair_vec(foot_below) == v)
	if not foot_ok:
		return "the foot leads nowhere"
	var head := s + d + W.UP
	if not w.standable(head) or (w.get_v(head) == W.STAIR and w.stair_vec(head) != v):
		return "the top leads nowhere"
	return ""


## Share of the main route's rooms that the quickest start-to-exit walk really passes through.
static func _main_share(m: Dictionary, steps: Array) -> float:
	var total := 0
	var hit := 0
	for r in m.rooms:
		if r.on_main and r.has("rect"):
			total += 1
			for s in steps:
				if r.rect.has_point(Vector2i(s.cell.x, s.cell.y)):
					hit += 1
					break
	return float(hit) / total if total > 0 else 1.0


static func _check_traps(graph: Dictionary, exit: Vector3i, add: Callable) -> void:
	var back := {}
	for a: Vector3i in graph:
		for e in graph[a]:
			if not back.has(e[0]):
				back[e[0]] = []
			back[e[0]].append(a)
	var ok := {exit: true}
	var queue: Array[Vector3i] = [exit]
	while not queue.is_empty():
		for a: Vector3i in back.get(queue.pop_back(), []):
			if not ok.has(a):
				ok[a] = true
				queue.append(a)
	var stuck := 0
	var first := Vector3i.ZERO
	for a: Vector3i in graph:
		if not ok.has(a):
			if stuck == 0:
				first = a
			stuck += 1
	if stuck > 0:
		add.call(&"trap", first, "%d spots with no way back out" % stuck)


## For every column with two or more floors: the floors must not be neighbours, a level shot past
## one must not hit a body on another, and mining from one must not pick a block on another.
static func _check_levels(w: W, graph: Dictionary, add: Callable) -> int:
	var by_column := {}
	for c: Vector3i in graph:
		var xy := Vector2i(c.x, c.y)
		if not by_column.has(xy):
			by_column[xy] = []
		by_column[xy].append(c)
	var mining := Mining.new(w, Structure.new(w))
	var stacked := 0
	for xy: Vector2i in by_column:
		var spots: Array = by_column[xy]
		if spots.size() < 2:
			continue
		stacked += 1
		for low: Vector3i in spots:
			for other: Vector3i in spots:
				if other == low:
					continue
				for e in graph[low]:
					if e[0] == other:
						add.call(&"level_leak", low, "walks straight to level %d" % other.z)
				for d in W.DIRS:
					var from := low + Vector3i(d.x, d.y, 0)
					if not w.is_open(from):
						continue
					var shot := Shots.fire_level(w, from, Vector2(xy) + Vector2(0.5, 0.5), 3.0, {other: 1})
					if shot.hit == &"target":
						add.call(&"level_leak", from, "shot hits a body on level %d" % other.z)
					var t := mining.target(from, xy)
					if t.ok or t.cell.z != from.z:
						add.call(&"level_leak", from, "mining picks level %d" % t.cell.z)
	return stacked


static func _check_settled(w: W, add: Callable) -> void:
	# Flood from bedrock through touching blocks; anything left over is floating.
	var held := PackedByteArray()
	held.resize(w.vox.size())
	var layer := w.size.x * w.size.y
	var steps: Array[int] = [1, -1, w.size.x, -w.size.x, layer, -layer]
	var stack := PackedInt32Array()
	for i in layer:
		if w.vox[i] == W.BEDROCK:
			held[i] = 1
			stack.append(i)
	while not stack.is_empty():
		var i := stack[-1]
		stack.resize(stack.size() - 1)
		var x := i % w.size.x
		for k in 6:
			if (k == 0 and x == w.size.x - 1) or (k == 1 and x == 0):
				continue
			var n := i + steps[k]
			if n < 0 or n >= held.size() or held[n] == 1 or w.vox[n] == W.AIR:
				continue
			@warning_ignore("integer_division")
			if (k == 2 or k == 3) and n / layer != i / layer:
				continue
			held[n] = 1
			stack.append(n)
	for i in held.size():
		if held[i] == 0 and w.vox[i] != W.AIR:
			add.call(&"floating_blocks", w.cell_of(i), W.NAMES[w.vox[i]])
			break
	var water := w.water.duplicate()
	if Water.step(w) > 0:
		add.call(&"unsettled_water", Vector3i.ZERO, "Water moves as soon as the map starts")
	w.water = water
