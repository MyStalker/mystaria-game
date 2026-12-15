class_name VisibilityMap
extends RefCounted
## Simulation side of Rascal's environmental line of sight. No nodes, no rendering.
##
## Every cell is UNSEEN, REMEMBERED or VISIBLE. VISIBLE cells mirror the live TerrainMap. When a
## cell leaves sight it keeps a snapshot of the terrain it had when last observed; changes made
## out of sight (collapses, generation edits) do not reach the snapshot until the cell is seen
## again. The prospector and enemy detection are separate channels and never write here.
##
## Sight rule: a cell is visible when a straight line from the eye (Rascal's exact position, not
## his cell) reaches any part of it without crossing another cell that blocks vision. A line that
## passes exactly through a corner between two cells is blocked if either of them blocks, so
## Rascal never sees through a diagonal crack between two touching walls. Sight is
## omnidirectional (independent of sprite facing) and only limited by `max_sight_tiles`, which
## is a rendering extent rather than a gameplay sight radius.
##
## The grid tracked here covers the map plus TerrainView's one-cell bedrock rim, i.e. cells
## (-1, -1) .. (size.x, size.y) inclusive. Outside that everything is UNSEEN and blocks sight.

## Emitted after update() with every cell whose state or remembered snapshot changed.
signal changed(cells: Array[Vector2i])

enum { UNSEEN = 0, REMEMBERED = 1, VISIBLE = 2 }

const NO_SNAPSHOT := -1
## Inset (in tiles) of edge sample points, so a sight line ends just inside the target cell. Must
## stay tiny: at grazing angles along a wall a larger inset makes the line clip the neighbour.
const EDGE_INSET := 0.001
## Positions along a facing edge that are tested after the cell centre, in order.
const EDGE_SAMPLES: Array[float] = [0.5, 0.15, 0.85]

var terrain: TerrainMap
## Largest distance (tiles, eye to cell centre) at which cells are evaluated.
var max_sight_tiles := 32.0
## Size of the tracked grid (map size + rim on both sides).
var grid_size: Vector2i

## Cell in the map's coordinates of grid index (0, 0).
var _offset := Vector2i(-1, -1)
var _state: PackedByteArray
var _snapshot: PackedInt32Array
var _blocks: PackedByteArray
## Per-update stamp of cells already evaluated by the flood, so nothing needs clearing.
var _stamp: PackedInt32Array
var _stamp_id := 0
var _visible: Array[int] = []
var _eye := Vector2.INF
## Scratch: transparent cells crossed by the last successful ray.
var _path := PackedInt32Array()
## Per-update stamp of cells found visible.
var _vis_stamp: PackedInt32Array
var _dirty := true
## Optional: func(cell: Vector2i) -> bool. When set, a cell in line of sight counts as visible only
## if this also says yes (the lighting feature passes "is the cell lit"). The eye's own cell is
## always visible.
var light_filter := Callable()


func _init(p_terrain: TerrainMap, p_max_sight_tiles: float = 32.0) -> void:
	terrain = p_terrain
	max_sight_tiles = p_max_sight_tiles
	grid_size = terrain.size + Vector2i(2, 2)
	var n := grid_size.x * grid_size.y
	_state = PackedByteArray()
	_state.resize(n)
	_snapshot = PackedInt32Array()
	_snapshot.resize(n)
	_snapshot.fill(NO_SNAPSHOT)
	_stamp = PackedInt32Array()
	_stamp.resize(n)
	_vis_stamp = PackedInt32Array()
	_vis_stamp.resize(n)
	_blocks = PackedByteArray()
	_blocks.resize(n)
	for i in n:
		_blocks[i] = 1 if terrain.blocks_vision(_cell_of(i)) else 0
	terrain.cell_changed.connect(_on_cell_changed)


# --- Queries -------------------------------------------------------------------------------

func get_state(cell: Vector2i) -> int:
	var i := _index(cell)
	return UNSEEN if i < 0 else _state[i]


func is_visible(cell: Vector2i) -> bool:
	return get_state(cell) == VISIBLE


## True for cells Rascal has ever seen (visible now or remembered).
func is_explored(cell: Vector2i) -> bool:
	return get_state(cell) != UNSEEN


## Terrain index Rascal last observed in the cell, or NO_SNAPSHOT if never seen. For VISIBLE cells
## this equals the live terrain as of the last update().
func remembered_terrain_index(cell: Vector2i) -> int:
	var i := _index(cell)
	return NO_SNAPSHOT if i < 0 else _snapshot[i]


## Cells currently visible.
func visible_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in _visible:
		out.append(_cell_of(i))
	return out


## True when terrain changed inside current sight since the last update() (e.g. excavation).
func needs_update() -> bool:
	return _dirty


func in_grid(cell: Vector2i) -> bool:
	return _index(cell) >= 0


## Map cell -> grid pixel (for textures that mirror the tracked grid).
func cell_to_grid(cell: Vector2i) -> Vector2i:
	return cell - _offset


func grid_to_cell(p: Vector2i) -> Vector2i:
	return p + _offset


# --- Update --------------------------------------------------------------------------------

## Recomputes sight from `eye` (world pixels). Returns the changed cells (also emitted).
func update(eye: Vector2) -> Array[Vector2i]:
	_eye = eye
	_dirty = false
	_stamp_id += 1
	var o := eye / float(Grid.TILE_SIZE)
	var origin := Vector2i(floori(o.x), floori(o.y))
	var now: Array[int] = []
	var oi := _index(origin)
	if oi >= 0:
		var queue: Array[int] = []
		_mark_visible(oi, now, queue, true)
		var head := 0
		var r2 := max_sight_tiles * max_sight_tiles
		while head < queue.size():
			var ci: int = queue[head]
			head += 1
			var c := _cell_of(ci)
			for d in Grid.NEIGHBORS_8:
				var n: Vector2i = c + d
				var ni := _index(n)
				if ni < 0 or _stamp[ni] == _stamp_id:
					continue
				_stamp[ni] = _stamp_id
				var dc := Vector2(n) + Vector2(0.5, 0.5) - o
				if dc.length_squared() > r2:
					continue
				if not cell_visible_from(o, n):
					continue
				_mark_visible(ni, now, queue)
				# Every cell the successful sight line crossed is visible too. This keeps the
				# flood complete where a cell is seen only through a sliver of a neighbour.
				for pi in _path:
					if _vis_stamp[pi] != _stamp_id:
						_stamp[pi] = _stamp_id
						_mark_visible(pi, now, queue)
		_fill_corners(now)
		if light_filter.is_valid():
			var kept: Array[int] = []
			for i in now:
				if i == oi or light_filter.call(_cell_of(i)):
					kept.append(i)
				else:
					_vis_stamp[i] = 0
			now = kept

	var changed_cells: Array[Vector2i] = []
	# Cells leaving sight become remembered; their snapshot is frozen as it is.
	var still := {}
	for i in now:
		still[i] = true
	for i in _visible:
		if not still.has(i):
			_state[i] = REMEMBERED
			changed_cells.append(_cell_of(i))
	# Cells in sight take the live terrain.
	for i in now:
		var cell := _cell_of(i)
		var live := terrain.get_terrain_index(cell)
		if _state[i] != VISIBLE or _snapshot[i] != live:
			_state[i] = VISIBLE
			_snapshot[i] = live
			changed_cells.append(cell)
	_visible = now
	if not changed_cells.is_empty():
		changed.emit(changed_cells)
	return changed_cells


## Is any part of `cell` visible from `o` (eye position in tile units)? Pure geometry against the
## current terrain; does not change state. Public for tests and future tools.
func cell_visible_from(o: Vector2, cell: Vector2i) -> bool:
	_path.clear()
	var origin := Vector2i(floori(o.x), floori(o.y))
	if cell == origin:
		return true
	var x0 := float(cell.x)
	var y0 := float(cell.y)
	if _ray_clear(o, Vector2(x0 + 0.5, y0 + 0.5), cell):
		return true
	# Edges facing the eye: a vertical edge (left or right) and/or a horizontal one.
	var vx := NAN
	if o.x < x0:
		vx = x0 + EDGE_INSET
	elif o.x > x0 + 1.0:
		vx = x0 + 1.0 - EDGE_INSET
	var hy := NAN
	if o.y < y0:
		hy = y0 + EDGE_INSET
	elif o.y > y0 + 1.0:
		hy = y0 + 1.0 - EDGE_INSET
	for f in EDGE_SAMPLES:
		if not is_nan(vx) and _ray_clear(o, Vector2(vx, y0 + f), cell):
			return true
		if not is_nan(hy) and _ray_clear(o, Vector2(x0 + f, hy), cell):
			return true
	return false


## Walks the grid cells crossed by the segment o -> p (Amanatides & Woo). True if it reaches
## `target` without crossing a vision-blocking cell. The eye's own cell never blocks. On success
## the grid indices of the transparent cells crossed (eye and target excluded) are in `_path`.
func _ray_clear(o: Vector2, p: Vector2, target: Vector2i) -> bool:
	_path.clear()
	var w := grid_size.x
	var gx := floori(o.x) - _offset.x
	var gy := floori(o.y) - _offset.y
	var tx := target.x - _offset.x
	var ty := target.y - _offset.y
	var dx := p.x - o.x
	var dy := p.y - o.y
	var step_x := 1 if dx > 0.0 else -1
	var step_y := 1 if dy > 0.0 else -1
	var t_max_x := INF
	var t_delta_x := INF
	if dx != 0.0:
		t_max_x = ((floorf(o.x) + (1.0 if dx > 0.0 else 0.0)) - o.x) / dx
		t_delta_x = absf(1.0 / dx)
	var t_max_y := INF
	var t_delta_y := INF
	if dy != 0.0:
		t_max_y = ((floorf(o.y) + (1.0 if dy > 0.0 else 0.0)) - o.y) / dy
		t_delta_y = absf(1.0 / dy)
	var gh := grid_size.y
	var guard := 4 * int(max_sight_tiles + 4.0)
	while guard > 0:
		guard -= 1
		if gx == tx and gy == ty:
			return true
		if t_max_x > 1.0 and t_max_y > 1.0:
			return true  # Segment ended inside the target (sample points sit inside it).
		if absf(t_max_x - t_max_y) < 1e-9:
			# Exactly through a corner: blocked if either side cell blocks.
			var ax := gx + step_x
			var by := gy + step_y
			if not (ax == tx and gy == ty) and (ax < 0 or ax >= w or gy < 0 or gy >= gh or _blocks[gy * w + ax] != 0):
				return false
			if not (gx == tx and by == ty) and (gx < 0 or gx >= w or by < 0 or by >= gh or _blocks[by * w + gx] != 0):
				return false
			gx = ax
			gy = by
			t_max_x += t_delta_x
			t_max_y += t_delta_y
		elif t_max_x < t_max_y:
			gx += step_x
			t_max_x += t_delta_x
		else:
			gy += step_y
			t_max_y += t_delta_y
		if gx == tx and gy == ty:
			return true
		if gx < 0 or gx >= w or gy < 0 or gy >= gh:
			return false
		var i := gy * w + gx
		if _blocks[i] != 0:
			return false
		_path.append(i)
	return false


# --- Internals -----------------------------------------------------------------------------

func _mark_visible(i: int, now: Array[int], queue: Array[int], force_queue := false) -> void:
	_vis_stamp[i] = _stamp_id
	now.append(i)
	if force_queue or _blocks[i] == 0:
		queue.append(i)


## A wall cell in the inside corner of a room touches the visible area only at one corner point,
## so no sight line reaches its interior and it would show as a black notch. Reveal it when the
## open cell diagonal to it is visible and both walls beside that corner are visible: Rascal is
## looking at the corner itself. Diagonal cracks are unaffected (the two cells beside a crack are
## walls, but the far cell is open, not a wall).
func _fill_corners(now: Array[int]) -> void:
	var count := now.size()
	for k in count:
		var di: int = now[k]
		if _blocks[di] != 0:
			continue
		var d := _cell_of(di)
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				var ci := _index(d + Vector2i(dx, dy))
				if ci < 0 or _vis_stamp[ci] == _stamp_id or _blocks[ci] == 0:
					continue
				var s1 := _index(d + Vector2i(dx, 0))
				var s2 := _index(d + Vector2i(0, dy))
				if s1 < 0 or s2 < 0:
					continue
				if _blocks[s1] != 0 and _blocks[s2] != 0 and _vis_stamp[s1] == _stamp_id and _vis_stamp[s2] == _stamp_id:
					_vis_stamp[ci] = _stamp_id
					now.append(ci)



func _blocks_at(cell: Vector2i) -> bool:
	var i := _index(cell)
	return true if i < 0 else _blocks[i] != 0


func _index(cell: Vector2i) -> int:
	var x := cell.x - _offset.x
	var y := cell.y - _offset.y
	if x < 0 or y < 0 or x >= grid_size.x or y >= grid_size.y:
		return -1
	return y * grid_size.x + x


func _cell_of(i: int) -> Vector2i:
	return Vector2i(i % grid_size.x, i / grid_size.x) + _offset


func _on_cell_changed(cell: Vector2i) -> void:
	var i := _index(cell)
	if i < 0:
		return
	_blocks[i] = 1 if terrain.blocks_vision(cell) else 0
	# Only a change Rascal can currently see affects his sight or his memory. A cell out of sight
	# cannot be on any clear sight line, so opening or closing it cannot change what he sees.
	if _state[i] == VISIBLE:
		_dirty = true
