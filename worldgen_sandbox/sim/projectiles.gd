extends RefCounted
## Projectiles travel through (x, y, level) space. They hit a target only when they pass through
## the block that target occupies, and any solid block, including a deck, stops them.

const W := preload("res://sim/voxel_world.gd")


## Chest-height centre of a body standing at `c`.
static func muzzle(c: Vector3i) -> Vector3:
	return Vector3(c) + Vector3(0.5, 0.5, 0.5)


## A level shot: never changes level, whatever is above or below the aim point on screen.
static func fire_level(w: W, from: Vector3i, aim: Vector2, max_range: float, targets: Dictionary) -> Dictionary:
	var start := muzzle(from)
	var dir := Vector3(aim.x - start.x, aim.y - start.y, 0.0)
	return cast(w, start, dir, max_range, targets)


## A deliberate shot at a body on any level.
static func fire_at(w: W, from: Vector3i, target: Vector3i, max_range: float, targets: Dictionary) -> Dictionary:
	return cast(w, muzzle(from), muzzle(target) - muzzle(from), max_range, targets)


## targets: {Vector3i: id}. Returns {hit: &"none"|&"wall"|&"target", cell, id, cells}.
static func cast(w: W, start: Vector3, dir: Vector3, max_range: float, targets: Dictionary) -> Dictionary:
	var c := Vector3i(start.floor())
	var cells: Array[Vector3i] = [c]
	if dir.length() < 0.0001:
		return {"hit": &"none", "cell": c, "id": null, "cells": cells}
	dir = dir.normalized()
	var step := Vector3i.ZERO
	var t_max := Vector3(INF, INF, INF)
	var t_delta := Vector3(INF, INF, INF)
	for i in 3:
		if absf(dir[i]) > 0.000001:
			step[i] = 1 if dir[i] > 0.0 else -1
			t_delta[i] = 1.0 / absf(dir[i])
			t_max[i] = ((c[i] + (1 if step[i] > 0 else 0)) - start[i]) / dir[i]
	while true:
		var t := minf(t_max.x, minf(t_max.y, t_max.z))
		if t > max_range:
			return {"hit": &"none", "cell": c, "id": null, "cells": cells}
		# Crossing exactly through an edge moves on every tied axis at once. It is blocked only
		# when every way around that edge is solid (no squeezing between two touching blocks).
		var tied: Array[int] = []
		for i in 3:
			if t_max[i] - t < 0.00001:
				tied.append(i)
		if tied.size() > 1:
			var blocked := true
			var side := c
			for i in tied:
				side = c
				side[i] += step[i]
				if w.is_open(side):
					blocked = false
			if blocked:
				return {"hit": &"wall", "cell": side, "id": null, "cells": cells}
		for i in tied:
			c[i] += step[i]
			t_max[i] += t_delta[i]
		cells.append(c)
		if w.is_solid(c):
			return {"hit": &"wall", "cell": c, "id": null, "cells": cells}
		if targets.has(c):
			return {"hit": &"target", "cell": c, "id": targets[c], "cells": cells}
	return {}
