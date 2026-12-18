extends RefCounted
## Seed -> cave. Order matters: the main route is planned first as one chain of hand-made rooms,
## and loops and optional branches are only added around it.
##
## 1. A self-avoiding walk over a 5x4 board, top row to bottom row, gives 8-12 main rooms.
## 2. Every seed gets the flooded basin, broken gallery and overlook, one per third of the route.
## 3. Each room's height is picked so its corridor needs at most two stairs.
## 4. Branches (optional dead ends) hang off it; loops join rooms that are close in both space
##    and route order, so a loop is an alternative and never skips most of the cave.

const W := preload("res://sim/voxel_world.gd")
const Rooms := preload("res://gen/room_templates.gd")
const Compiler := preload("res://gen/layout_compiler.gd")

const BOARD := Vector2i(5, 4)
const PITCH := Vector2i(18, 16)
const MARGIN := 4
const LEVELS := 10
const MAIN_MIN := 8
const MAIN_MAX := 12
const BRANCHES_MIN := 2
const BRANCHES_MAX := 5
const LOOPS_MAX := 3
## All loops together may let the player bypass at most this many rooms of the route.
const LOOP_MAX_SKIP := 2
const MAX_STEP := 2
const BASE_MIN := 1
const BASE_MAX := 4
const ATTEMPTS := 60
const SIDES := {Vector2i(1, 0): "E", Vector2i(-1, 0): "W", Vector2i(0, 1): "S", Vector2i(0, -1): "N"}

var rng := RandomNumberGenerator.new()
var world: W
## Board slot -> room record (see _make_room).
var slots := {}
var links := []


static func generate(p_seed: int) -> Dictionary:
	for attempt in ATTEMPTS:
		var g = new()
		g.rng.seed = hash([p_seed, attempt])
		var out: Dictionary = g._try(p_seed)
		if not out.is_empty():
			out["attempt"] = attempt
			return out
	push_error("Seed %d: no layout in %d attempts" % [p_seed, ATTEMPTS])
	return {}


func _try(p_seed: int) -> Dictionary:
	var walk := _main_walk()
	if walk.is_empty() or not _place_main(walk):
		return {}
	_add_branches()
	if _count(&"branch") < BRANCHES_MIN or not _add_loops():
		return {}
	_build_world()
	return _describe(p_seed, walk)


func _count(kind: StringName) -> int:
	var n := 0
	for l in links:
		if l.kind == kind:
			n += 1
	return n


func _shuffled(a: Array) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func _on_board(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < BOARD.x and p.y < BOARD.y


func _main_walk() -> Array[Vector2i]:
	for n in 40:
		var walk: Array[Vector2i] = [Vector2i(rng.randi_range(0, BOARD.x - 1), 0)]
		while walk.size() < MAIN_MAX:
			var next := Vector2i(-1, -1)
			for d: Vector2i in _shuffled(SIDES.keys()):
				var p: Vector2i = walk[-1] + d
				# Wander sideways more than up, so the route reads as a descent.
				if _on_board(p) and not walk.has(p) and (d.y >= 0 or rng.randf() < 0.35):
					next = p
					break
			if next.x < 0:
				break
			walk.append(next)
			if next.y == BOARD.y - 1 and walk.size() >= MAIN_MIN and rng.randf() < 0.5:
				break
		if walk.size() >= MAIN_MIN and walk[-1].y == BOARD.y - 1:
			return walk
	return []


func _port_level(t: Dictionary, side: String) -> int:
	return Compiler.levels(t.floor)[_port_tile(t, side)]


func _port_tile(t: Dictionary, side: String) -> Vector2i:
	var size := Vector2i((t.floor[0] as String).length(), t.floor.size())
	match side:
		"N": return Vector2i(t.ports.N, 0)
		"S": return Vector2i(t.ports.S, size.y - 1)
		"W": return Vector2i(0, t.ports.W)
	return Vector2i(size.x - 1, t.ports.E)


func _make_room(slot: Vector2i, id: StringName) -> Dictionary:
	var t := Rooms.get_room(id, rng.randf() < 0.5)
	var size := Vector2i((t.floor[0] as String).length(), t.floor.size())
	@warning_ignore("integer_division")
	var at := Vector2i(MARGIN, MARGIN) + slot * PITCH + Vector2i((11 - size.x) / 2, (9 - size.y) / 2)
	return {"id": id, "t": t, "at": at, "base": 0, "main": -1, "depth": 0, "slot": slot}


## Level difference of a corridor from room a to room b.
func _rise(a: Dictionary, b: Dictionary) -> int:
	var d: Vector2i = b.slot - a.slot
	return (b.base + _port_level(b.t, SIDES[-d])) - (a.base + _port_level(a.t, SIDES[d]))


## Picks a height for `b` that its corridor from `a` can reach. False when there is none.
func _fit_base(a: Dictionary, b: Dictionary) -> bool:
	for base: int in _shuffled(range(BASE_MIN, BASE_MAX + 1)):
		b.base = base
		if absi(_rise(a, b)) <= MAX_STEP:
			return true
	return false


func _place_main(walk: Array[Vector2i]) -> bool:
	var n := walk.size()
	var ids: Array[StringName] = []
	ids.resize(n)
	ids[0] = &"entrance"
	ids[n - 1] = &"exit"
	var thirds := _shuffled(Rooms.ids(&"signature"))
	for k in 3:
		@warning_ignore("integer_division")
		var lo := 1 + k * (n - 2) / 3
		@warning_ignore("integer_division")
		var hi := (k + 1) * (n - 2) / 3
		ids[rng.randi_range(lo, hi)] = thirds[k]
	for i in range(1, n - 1):
		if ids[i] == &"":
			for id: StringName in _shuffled(Rooms.ids(&"plain")):
				if id != ids[i - 1] and id != ids[i + 1]:
					ids[i] = id
					break
	for i in n:
		var room := _make_room(walk[i], ids[i])
		room.main = i
		room.depth = i
		if i == 0:
			room.base = rng.randi_range(2, BASE_MAX)
		else:
			if not _fit_base(slots[walk[i - 1]], room):
				return false
			links.append({"a": walk[i - 1], "b": walk[i], "kind": &"main"})
		slots[walk[i]] = room
	return true


func _add_branches() -> void:
	var want := rng.randi_range(BRANCHES_MIN, BRANCHES_MAX)
	var pool: Array = Rooms.ids(&"reward") + Rooms.ids(&"plain")
	var made := 0
	for pass_n in 2:  # the second pass lets a branch grow one room deeper
		for slot: Vector2i in _shuffled(slots.keys()):
			for d: Vector2i in _shuffled(SIDES.keys()):
				var p := slot + d
				var from: Dictionary = slots[slot]
				if made >= want or not _on_board(p) or slots.has(p):
					continue
				if from.id == &"exit" or from.id == &"entrance":
					continue
				# The first branch is always a reward, so leaving the route pays off.
				var id: StringName = &"ore_pocket" if made == 0 else _shuffled(pool)[0]
				var room := _make_room(p, id)
				if not _fit_base(from, room):
					continue
				room.depth = from.depth
				slots[p] = room
				links.append({"a": slot, "b": p, "kind": &"branch"})
				made += 1


func _linked(a: Vector2i, b: Vector2i) -> bool:
	for l in links:
		if (l.a == a and l.b == b) or (l.a == b and l.b == a):
			return true
	return false


func _add_loops() -> bool:
	var options := []
	for a: Vector2i in slots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var b := a + d
			if not slots.has(b) or _linked(a, b):
				continue
			var ra: Dictionary = slots[a]
			var rb: Dictionary = slots[b]
			if ra.id == &"exit" or rb.id == &"exit" or absi(_rise(ra, rb)) > MAX_STEP:
				continue
			if absi(ra.depth - rb.depth) <= LOOP_MAX_SKIP + 1:
				options.append({"a": a, "b": b, "kind": &"loop"})
	var length := 0
	for slot: Vector2i in slots:
		length = maxi(length, slots[slot].main + 1)
	var made := 0
	for option in _shuffled(options):
		if made >= LOOPS_MAX:
			break
		links.append(option)
		# Two loops can chain through a side room, so measure the whole map, not each loop.
		if _fewest_main_rooms() < length - LOOP_MAX_SKIP:
			links.pop_back()
		else:
			made += 1
	return made > 0


## Fewest main rooms anyone can pass through from entrance to exit, over every link so far.
func _fewest_main_rooms() -> int:
	var best := {}
	for slot: Vector2i in slots:
		best[slot] = 1 if slots[slot].main == 0 else 999
	for n in slots.size():
		for l in links:
			for pair: Array in [[l.a, l.b], [l.b, l.a]]:
				var cost: int = best[pair[0]] + (1 if slots[pair[1]].main >= 0 else 0)
				best[pair[1]] = mini(best[pair[1]], cost)
	for slot: Vector2i in slots:
		if slots[slot].id == &"exit":
			return best[slot]
	return 0


func _build_world() -> void:
	world = W.new(Vector3i(MARGIN * 2 + PITCH.x * (BOARD.x - 1) + 11, MARGIN * 2 + PITCH.y * (BOARD.y - 1) + 9, LEVELS))
	_fill_rock()
	Compiler.seal(world, true, true)
	for slot: Vector2i in slots:
		var r: Dictionary = slots[slot]
		Compiler.stamp(world, r.t, r.at, r.base)
	for l in links:
		l["cells"] = _carve_link(slots[l.a], slots[l.b], 2 if l.kind == &"main" else 1)


func _fill_rock() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	var ore := FastNoiseLite.new()
	ore.seed = rng.randi()
	ore.frequency = 0.16
	var i := 0  # same order as idx(); written directly because this loop covers every block
	for z in LEVELS:
		for y in world.size.y:
			for x in world.size.x:
				var n := noise.get_noise_3d(x, y, z * 3) + float(y) / world.size.y * 0.35 - 0.15
				var v: int = W.SOFT if n < -0.15 else (W.HARD if n > 0.3 else W.STONE)
				if ore.get_noise_3d(x, y, z * 2) > 0.52:
					v = W.ORE
				world.vox[i] = v
				i += 1


## Carves a corridor between facing ports and returns its centre line. Stairs sit in the first
## straight stretch, after one flat landing tile, so a corner is never on a stair.
func _carve_link(a: Dictionary, b: Dictionary, width: int) -> Array[Vector3i]:
	var d: Vector2i = b.slot - a.slot
	var from: Vector2i = a.at + _port_tile(a.t, SIDES[d]) + d
	var to: Vector2i = b.at + _port_tile(b.t, SIDES[-d]) - d
	var across := Vector2i(absi(d.y), absi(d.x))
	var along := Vector2i(absi(d.x), absi(d.y))
	var level: int = a.base + _port_level(a.t, SIDES[d])
	var rise := _rise(a, b)
	var gap := absi((to - from).x * d.x + (to - from).y * d.y)
	@warning_ignore("integer_division")
	var bend := maxi(gap / 2, absi(rise) + 1)
	var line: Array[Vector3i] = []
	for k in bend + 1:
		var p := from + d * k
		if k >= 1 and k <= absi(rise):
			var z := level if rise > 0 else level - 1
			_carve(p, across, width, z, W.DIRS.find(d if rise > 0 else -d))
			line.append(Vector3i(p.x, p.y, z))
			level += signi(rise)
		else:
			_carve(p, across, width, level, -1)
			line.append(Vector3i(p.x, p.y, level))
	# Sideways stretch. Its extra width runs toward the far end, away from the stairs.
	var corner := from + d * bend
	var shift := (to - from) * across
	var side := shift.sign()
	for k in range(1, absi(shift.x + shift.y) + 1):
		var p := corner + side * k
		for i in width:
			_carve(p + d * i, along, 1, level, -1)
			_carve(p + d * i + across * (width - 1), along, 1, level, -1)
		line.append(Vector3i(p.x, p.y, level))
	var p2 := corner + shift
	while p2 != to:
		p2 += d
		_carve(p2, across, width, level, -1)
		line.append(Vector3i(p2.x, p2.y, level))
	return line


func _carve(p: Vector2i, across: Vector2i, width: int, level: int, stair: int) -> void:
	for i in width:
		var q := p + across * i
		Compiler.open_column(world, q, level, level + (3 if stair >= 0 else 2))
		if stair >= 0:
			var c := Vector3i(q.x, q.y, level)
			world.set_v(c, W.STAIR)
			world.stair_dir[world.idx(c)] = stair


func _describe(p_seed: int, walk: Array[Vector2i]) -> Dictionary:
	var rooms := []
	var main := []
	main.resize(walk.size())
	for slot: Vector2i in slots:
		var r: Dictionary = slots[slot]
		var an: Vector2i = r.t.anchor
		var lv: int = r.t.anchor_level if r.t.has("anchor_level") else Compiler.levels(r.t.floor)[an]
		var anchor := Vector3i(r.at.x + an.x, r.at.y + an.y, r.base + lv)
		rooms.append({
			"id": r.id, "label": r.t.label, "on_main": r.main >= 0, "order": r.main, "anchor": anchor,
			"rect": Rect2i(r.at, Vector2i((r.t.floor[0] as String).length(), r.t.floor.size())),
		})
		if r.main >= 0:
			main[r.main] = anchor
	var corridors := []
	for l in links:
		corridors.append({"kind": l.kind, "cells": l.cells})
	return {
		"world": world, "kind": "cave", "seed": p_seed, "start": main[0], "exit": main[-1],
		"rooms": rooms, "corridors": corridors, "main": main, "targets": {},
		"spring": Vector3i(-1, -1, -1),
	}
