class_name CarvingBlock
extends RefCounted
## The Trufula blank in the clamp: a grid of material cells (0 = gone, 1 = whole) seen from the
## side, and the target silhouette it is being carved into. Pure logic, no drawing: the minigame
## draws it and the tests poke it directly.
##
## Grid units are cells: x runs along the blank (0 to `w`), y across it (0 to `h`), cell (i, j)
## has its centre at (i + 0.5, j + 0.5). A cell belongs to the target when its centre lies
## inside the shape's profile (CarvingConfig.shapes): the profile gives the half thickness of the
## finished piece at each point along it, symmetric about the centre line.
##
## The three ways material goes:
##   kerf()    the saw: everything within the kerf's half width of a line segment goes at once
##   chip()    the chisel: an oval chip in front of the edge, along the chisel's direction
##   abrade()  the file: shaves a little off every exposed cell under its face
## and settle(): any lump of material no longer joined to the target falls away (so a saw cut
## across a corner drops the whole corner).
##
## Nothing is ever added back: a target cell that loses material is an overcut for good.

## Cells below this much material count as gone for joins and exposure.
const PRESENT := 0.5

var w: int = 120
var h: int = 30
## Material in each cell, row by row (index = j * w + i).
var cells: PackedFloat32Array = PackedFloat32Array()
## 1 where the cell's centre is inside the target shape.
var target: PackedByteArray = PackedByteArray()
## Target profile in cells: [Vector2(x, half_thickness)], x increasing.
var profile: PackedVector2Array = PackedVector2Array()
var target_cells: int = 0
var waste_cells: int = 0
## Target cells on the outline (a neighbour outside the target, or the block edge). Scores are
## averaged over this, so they read as "cells deep" all round the piece.
var perimeter: int = 1
## Set by settle() when the target itself has been cut into separate pieces.
var severed: bool = false
var sever_min_share: float = 0.05

## Waste that fell away in the last settle(): [{"centre": Vector2, "cells": int}] (for the
## falling-chunk effect and its sound). Cleared by the minigame after reading.
var fallen: Array[Dictionary] = []
## Set whenever a cell drops below PRESENT, so settle() knows it has work to do.
var needs_settle: bool = false
## Bumped on every change (the minigame redraws its texture when it moves).
var revision: int = 0


## Builds a fresh blank `p_w` x `p_h` cells and its target from a profile given as shares:
## Vector2(share of the blank's length, share of its half height).
func setup(p_w: int, p_h: int, shape_points: PackedVector2Array) -> void:
	w = maxi(8, p_w)
	h = maxi(6, p_h)
	cells = PackedFloat32Array()
	cells.resize(w * h)
	cells.fill(1.0)
	profile = PackedVector2Array()
	for p in shape_points:
		profile.append(Vector2(p.x * w, p.y * h * 0.5))
	target = PackedByteArray()
	target.resize(w * h)
	target_cells = 0
	for j in h:
		for i in w:
			var inside := in_target_point(Vector2(i + 0.5, j + 0.5))
			target[j * w + i] = 1 if inside else 0
			if inside:
				target_cells += 1
	waste_cells = w * h - target_cells
	perimeter = 0
	for j in h:
		for i in w:
			if target[j * w + i] == 1 and _on_outline(i, j):
				perimeter += 1
	perimeter = maxi(perimeter, 1)
	severed = false
	revision += 1


func centre_y() -> float:
	return h * 0.5


## Half thickness of the target at x (cells); -1 outside its length.
func half_at(x: float) -> float:
	if profile.size() < 2 or x < profile[0].x or x > profile[profile.size() - 1].x:
		return -1.0
	for k in profile.size() - 1:
		var a := profile[k]
		var b := profile[k + 1]
		if x <= b.x:
			var t := 0.0 if is_equal_approx(a.x, b.x) else (x - a.x) / (b.x - a.x)
			return lerpf(a.y, b.y, t)
	return profile[profile.size() - 1].y


func in_target_point(p: Vector2) -> bool:
	var half := half_at(p.x)
	return half >= 0.0 and absf(p.y - centre_y()) <= half


func idx(i: int, j: int) -> int:
	return j * w + i


func in_bounds(i: int, j: int) -> bool:
	return i >= 0 and j >= 0 and i < w and j < h


func value(i: int, j: int) -> float:
	return cells[j * w + i] if in_bounds(i, j) else 0.0


func is_target(i: int, j: int) -> bool:
	return in_bounds(i, j) and target[j * w + i] == 1


func present(i: int, j: int) -> bool:
	return value(i, j) >= PRESENT


## True when the cell has material and a side open to the air (a neighbour that is gone, or the
## edge of the blank): only these can be filed.
func exposed(i: int, j: int) -> bool:
	if value(i, j) <= 0.0:
		return false
	return not present(i - 1, j) or not present(i + 1, j) or not present(i, j - 1) or not present(i, j + 1)


func _on_outline(i: int, j: int) -> bool:
	return not is_target(i - 1, j) or not is_target(i + 1, j) or not is_target(i, j - 1) or not is_target(i, j + 1)


# --- Taking material away ---------------------------------------------------------------------------

## Lowers one cell by up to `amount`. Returns what actually came off and records the change.
func _take(i: int, j: int, amount: float, out: Dictionary) -> void:
	var k := j * w + i
	var v := cells[k]
	if v <= 0.0 or amount <= 0.0:
		return
	var nv := v - amount
	if nv < 0.02:
		nv = 0.0
	var took := v - nv
	cells[k] = nv
	if v >= PRESENT and nv < PRESENT:
		needs_settle = true
	out.removed += took
	if target[k] == 1:
		out.overcut += took
	else:
		out.waste += took
	if took > 0.0:
		out.points.append(Vector2(i + 0.5, j + 0.5))


static func _new_out() -> Dictionary:
	return {"removed": 0.0, "waste": 0.0, "overcut": 0.0, "points": PackedVector2Array()}


## The saw: removes everything within `half_width` of the segment a -> b.
## Returns {removed, waste, overcut, points}.
func kerf(a: Vector2, b: Vector2, half_width: float) -> Dictionary:
	var out := _new_out()
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (half_width + 1.0)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (half_width + 1.0)
	for j in range(maxi(0, floori(lo.y)), mini(h, ceili(hi.y) + 1)):
		for i in range(maxi(0, floori(lo.x)), mini(w, ceili(hi.x) + 1)):
			var c := Vector2(i + 0.5, j + 0.5)
			if _dist_to_segment(c, a, b) <= half_width:
				_take(i, j, 1.0, out)
	if out.removed > 0.0:
		revision += 1
	return out


## Cells the kerf a -> b would cut that belong to the target (for the cut-line warning).
func kerf_target_cells(a: Vector2, b: Vector2, half_width: float) -> PackedVector2Array:
	var hits := PackedVector2Array()
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (half_width + 1.0)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (half_width + 1.0)
	for j in range(maxi(0, floori(lo.y)), mini(h, ceili(hi.y) + 1)):
		for i in range(maxi(0, floori(lo.x)), mini(w, ceili(hi.x) + 1)):
			if target[j * w + i] == 1 and cells[j * w + i] > 0.0 \
					and _dist_to_segment(Vector2(i + 0.5, j + 0.5), a, b) <= half_width:
				hits.append(Vector2(i + 0.5, j + 0.5))
	return hits


## True if a cell centre lies inside the chisel's oval chip: starting at `edge`, running
## `length` along `dir` and `half_width` either side at its widest.
static func in_chip(c: Vector2, edge: Vector2, dir: Vector2, length: float, half_width: float) -> bool:
	if length <= 0.0 or half_width <= 0.0:
		return false
	var rel := c - edge
	var along := rel.dot(dir)
	if along < 0.0 or along > length:
		return false
	var across := absf(rel.dot(dir.orthogonal()))
	var u := along / length * 2.0 - 1.0
	return across <= half_width * sqrt(maxf(0.0, 1.0 - u * u))


## The chisel: knocks out an oval chip in front of the edge. Returns {removed, waste, overcut, points}.
func chip(edge: Vector2, dir: Vector2, length: float, half_width: float) -> Dictionary:
	var out := _new_out()
	dir = dir.normalized()
	var r := length + half_width + 1.0
	for j in range(maxi(0, floori(edge.y - r)), mini(h, ceili(edge.y + r) + 1)):
		for i in range(maxi(0, floori(edge.x - r)), mini(w, ceili(edge.x + r) + 1)):
			if in_chip(Vector2(i + 0.5, j + 0.5), edge, dir, length, half_width):
				_take(i, j, 1.0, out)
	if out.removed > 0.0:
		revision += 1
	return out


func chip_target_cells(edge: Vector2, dir: Vector2, length: float, half_width: float) -> PackedVector2Array:
	var hits := PackedVector2Array()
	dir = dir.normalized()
	var r := length + half_width + 1.0
	for j in range(maxi(0, floori(edge.y - r)), mini(h, ceili(edge.y + r) + 1)):
		for i in range(maxi(0, floori(edge.x - r)), mini(w, ceili(edge.x + r) + 1)):
			if target[j * w + i] == 1 and cells[j * w + i] > 0.0 \
					and in_chip(Vector2(i + 0.5, j + 0.5), edge, dir, length, half_width):
				hits.append(Vector2(i + 0.5, j + 0.5))
	return hits


## True if a cell centre is under the file's face: `length` along `dir`, centred on `centre`,
## `thickness` across it (centred too).
static func in_face(c: Vector2, centre: Vector2, dir: Vector2, length: float, thickness: float) -> bool:
	var rel := c - centre
	return absf(rel.dot(dir)) <= length * 0.5 and absf(rel.dot(dir.orthogonal())) <= thickness * 0.5


## Cells under the file's face: [Vector2i].
func face_cells(centre: Vector2, dir: Vector2, length: float, thickness: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	dir = dir.normalized()
	var r := length * 0.5 + thickness + 1.0
	for j in range(maxi(0, floori(centre.y - r)), mini(h, ceili(centre.y + r) + 1)):
		for i in range(maxi(0, floori(centre.x - r)), mini(w, ceili(centre.x + r) + 1)):
			if in_face(Vector2(i + 0.5, j + 0.5), centre, dir, length, thickness):
				out.append(Vector2i(i, j))
	return out


## The file: every exposed cell under the face loses `amount`. Only the surface goes, a layer
## at a time. Returns {removed, waste, overcut, points}.
func abrade(centre: Vector2, dir: Vector2, length: float, thickness: float, amount: float) -> Dictionary:
	var out := _new_out()
	var hit: Array[Vector2i] = []
	for c in face_cells(centre, dir, length, thickness):
		if exposed(c.x, c.y):
			hit.append(c)
	for c in hit:
		_take(c.x, c.y, amount, out)
	if out.removed > 0.0:
		revision += 1
	return out


## Material still under the file's face: {waste, target} (target counts only exposed cells, the
## ones the file would bite next).
func face_material(centre: Vector2, dir: Vector2, length: float, thickness: float) -> Dictionary:
	var waste := 0.0
	var tgt := 0.0
	for c in face_cells(centre, dir.normalized(), length, thickness):
		var k := c.y * w + c.x
		if target[k] == 1:
			if exposed(c.x, c.y):
				tgt += cells[k]
		else:
			waste += cells[k]
	return {"waste": waste, "target": tgt}


# --- Lumps falling away --------------------------------------------------------------------------

## Drops every lump of material that is no longer joined to the target (4-way joins between
## cells with at least PRESENT material). Lumps that hold any target cell stay. If the target
## has been cut into two or more sizeable pieces, sets `severed`. Returns the waste that fell.
func settle() -> float:
	needs_settle = false
	var n := w * h
	var label := PackedInt32Array()
	label.resize(n)
	label.fill(-1)
	var dropped := 0.0
	var target_parts: Array[int] = []
	var stack := PackedInt32Array()
	var comp := 0
	for start in n:
		if label[start] != -1 or cells[start] < PRESENT:
			continue
		var members := PackedInt32Array()
		var holds_target := 0
		stack.clear()
		stack.append(start)
		label[start] = comp
		while not stack.is_empty():
			var k: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			members.append(k)
			if target[k] == 1:
				holds_target += 1
			var i := k % w
			var j := k / w
			if i > 0 and label[k - 1] == -1 and cells[k - 1] >= PRESENT:
				label[k - 1] = comp
				stack.append(k - 1)
			if i < w - 1 and label[k + 1] == -1 and cells[k + 1] >= PRESENT:
				label[k + 1] = comp
				stack.append(k + 1)
			if j > 0 and label[k - w] == -1 and cells[k - w] >= PRESENT:
				label[k - w] = comp
				stack.append(k - w)
			if j < h - 1 and label[k + w] == -1 and cells[k + w] >= PRESENT:
				label[k + w] = comp
				stack.append(k + w)
		if holds_target > 0:
			target_parts.append(holds_target)
		else:
			var centre := Vector2.ZERO
			for k in members:
				dropped += cells[k]
				cells[k] = 0.0
				centre += Vector2(k % w + 0.5, k / w + 0.5)
			fallen.append({"centre": centre / maxf(1.0, members.size()), "cells": members.size(),
				"members": members})
		comp += 1
	# Crumbs left loose around a fallen lump (cells under PRESENT with no present neighbour) go too.
	if dropped > 0.0:
		for k in n:
			var v := cells[k]
			if v > 0.0 and v < PRESENT and target[k] == 0:
				var i := k % w
				var j := k / w
				if not present(i - 1, j) and not present(i + 1, j) and not present(i, j - 1) and not present(i, j + 1):
					dropped += v
					cells[k] = 0.0
		revision += 1
	if target_parts.size() > 1:
		target_parts.sort()
		var second: int = target_parts[target_parts.size() - 2]
		if second >= maxi(2, int(target_cells * sever_min_share)):
			severed = true
	return dropped


# --- Measuring ---------------------------------------------------------------------------------------

## {excess (waste material still on), overcut (target material gone), excess_depth, overcut_depth
## (each averaged over the outline, in cells), waste_removed_share (0 to 1)}.
func measure() -> Dictionary:
	var excess := 0.0
	var overcut := 0.0
	for k in w * h:
		if target[k] == 1:
			overcut += 1.0 - cells[k]
		else:
			excess += cells[k]
	return {"excess": excess, "overcut": overcut,
		"excess_depth": excess / perimeter, "overcut_depth": overcut / perimeter,
		"waste_removed_share": 1.0 - excess / maxf(1.0, waste_cells)}


# --- Saving -------------------------------------------------------------------------------------------

## Cells packed one byte each (0 to 255), for CraftWorkpiece.state.
func cells_to_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(w * h)
	for k in w * h:
		b[k] = clampi(roundi(cells[k] * 255.0), 0, 255)
	return b


func cells_from_bytes(b: PackedByteArray) -> void:
	if b.size() != w * h:
		return
	for k in w * h:
		cells[k] = b[k] / 255.0
	revision += 1


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 <= 0.000001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
