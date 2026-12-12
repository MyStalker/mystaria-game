class_name Excavation
extends RefCounted
## Excavation rules (simulation only, no nodes or drawing). Decides whether a cell can be struck,
## applies tool work to TerrainMap, wears the tool, awards drops to the inventory and announces
## outcomes on Events. MiningFeature drives it from input; tests drive it directly.
##
## Targeting is directional: find_target() walks from Rascal toward the mouse and picks the first
## solid cell within the tool's reach, so the cursor never has to be over the tile.
##
## Strike pipeline: tool usable -> target valid (solid, breakable, in reach, line of reach clear)
## -> work energy available -> damage, durability, break, drop. A refused strike changes nothing.

## Visible damage stages. 0..3 are what a standing cell can show; BROKEN is reported by the strike
## that removes the cell (tile_struck stage 4, followed by tile_broken).
enum Stage { UNDAMAGED, LIGHT, HEAVY, NEARLY, BROKEN }

enum Status {
	HIT,            ## Damaged the cell; it still stands.
	BROKE,          ## The strike broke the cell.
	NO_TOOL,        ## No pickaxe given.
	TOOL_EXHAUSTED, ## Durability is zero; repair needed.
	NO_WORK,        ## Survival refused the work cost.
	NOT_SOLID,      ## Open ground: nothing to strike.
	UNBREAKABLE,    ## Bedrock and other non-excavatable terrain.
	OUT_OF_REACH,   ## The cell's nearest edge is further than the tool's reach.
	BLOCKED,        ## Another solid cell lies between Rascal and the target.
}


class StrikeResult:
	extends RefCounted
	var status: Status
	var cell: Vector2i
	var terrain: TerrainDef  ## Terrain that was struck (before breaking).
	var stage: int = 0       ## Stage after the strike (Stage.BROKEN when broken).
	var drop_item: ItemDef
	var collected: int = 0   ## Units that went into the inventory.
	var overflow: int = 0    ## Units that did not fit (inventory full); the caller drops them.
	var xp: int = 0

	func landed() -> bool:
		return status == Status.HIT or status == Status.BROKE


var map: TerrainMap
var inventory: Inventory
var config: MiningConfig
## Object with try_spend_work(units: float) -> bool. When null, the first node in group
## &"player_stats" is used; when there is none, work is always available.
var work_provider: Object
## Prototype mining XP counter (TerrainDef.mining_xp per broken cell).
var xp_total := 0


func _init(p_map: TerrainMap, p_inventory: Inventory, p_config: MiningConfig) -> void:
	map = p_map
	inventory = p_inventory
	config = p_config


## Strikes `cell` with `tool` swung from world position `from`. Returns what happened.
func strike(cell: Vector2i, tool: ToolInstance, from: Vector2) -> StrikeResult:
	var r := StrikeResult.new()
	r.cell = cell
	r.terrain = map.get_terrain(cell)
	if tool == null:
		r.status = Status.NO_TOOL
		return r
	if not tool.is_usable():
		r.status = Status.TOOL_EXHAUSTED
		return r
	var target := check_target(map, from, cell, tool.def.reach_tiles)
	if target != Status.HIT:
		r.status = target
		return r
	if not _try_spend_work(config.work_per_strike):
		r.status = Status.NO_WORK
		return r

	var def := r.terrain
	var was_usable := tool.is_usable()
	tool.wear(config.durability_per_strike)
	var damage := map.get_damage(cell) + tool.def.mining_power
	# Same tolerance as TerrainDef.strikes_needed so strike counts always agree.
	if damage + 0.0001 * tool.def.mining_power >= def.hardness:
		r.status = Status.BROKE
		r.stage = Stage.BROKEN
		Events.tile_struck.emit(cell, def.impact_category, r.stage)
		map.set_terrain(cell, def.broken_into)
		Events.tile_broken.emit(cell, def.id)
		r.xp = def.mining_xp
		xp_total += r.xp
		if def.drop_item != null and def.drop_quantity > 0:
			r.drop_item = def.drop_item
			var leftover := inventory.collect(def.drop_item, def.drop_quantity) if inventory != null else def.drop_quantity
			r.collected = def.drop_quantity - leftover
			r.overflow = leftover
			if r.collected > 0:
				Events.item_collected.emit(def.drop_item.id, r.collected, Grid.cell_to_world(cell))
	else:
		r.status = Status.HIT
		map.set_damage(cell, damage)
		r.stage = stage_for_ratio(damage / def.hardness)
		Events.tile_struck.emit(cell, def.impact_category, r.stage)
	if was_usable and not tool.is_usable():
		Events.tool_exhausted.emit(tool.def.id)
	return r


## Restores a tool to full durability (debug repair; later the smithing repair interaction).
static func repair(tool: ToolInstance) -> void:
	if tool == null:
		return
	tool.repair_full()
	Events.tool_repaired.emit(tool.def.id)


## The single work-cost hook. Survival's stats node (group &"player_stats") decides whether
## Rascal has the food, water or mana to work, and refuses atomically. Without it, work is always
## available, so mining runs on its own.
func _try_spend_work(units: float) -> bool:
	var provider := _work_provider()
	if provider != null and provider.has_method(&"try_spend_work"):
		return provider.try_spend_work(units)
	return true


## Read-only check for UI (aim colour). Never spends anything.
func can_work() -> bool:
	var provider := _work_provider()
	if provider != null and provider.has_method(&"can_work"):
		return provider.can_work(config.work_per_strike)
	return true


func _work_provider() -> Object:
	if work_provider != null:
		return work_provider
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(&"player_stats") if tree != null else null


## Damage stage for a damage ratio (0..1). Any damage shows at least LIGHT; the stage then grows in
## thirds, so 4 strikes read light, heavy, nearly, broken and 6 read L, L, H, H, N, broken.
static func stage_for_ratio(ratio: float) -> int:
	if ratio <= 0.0:
		return Stage.UNDAMAGED
	if ratio >= 1.0:
		return Stage.BROKEN
	return clampi(ceili(ratio * 3.0 - 0.0001), Stage.LIGHT, Stage.NEARLY)


## Current damage stage of a standing cell.
static func damage_stage(p_map: TerrainMap, cell: Vector2i) -> int:
	return mini(stage_for_ratio(p_map.get_damage_ratio(cell)), Stage.NEARLY)


## Whether `cell` can be struck from world position `from`. Returns Status.HIT when it can,
## otherwise NOT_SOLID, UNBREAKABLE, OUT_OF_REACH or BLOCKED.
static func check_target(p_map: TerrainMap, from: Vector2, cell: Vector2i, reach_tiles: float) -> Status:
	var def := p_map.get_terrain(cell)
	if not def.solid:
		return Status.NOT_SOLID
	if not def.excavatable or def.hardness <= 0.0:
		return Status.UNBREAKABLE
	if edge_distance(from, cell) > reach_tiles * Grid.TILE_SIZE + 0.001:
		return Status.OUT_OF_REACH
	if not line_of_reach(p_map, from, cell):
		return Status.BLOCKED
	return Status.HIT


## Distance in pixels from a world position to the nearest point of a cell (0 inside it).
static func edge_distance(from: Vector2, cell: Vector2i) -> float:
	var r := Grid.cell_rect(cell)
	return from.distance_to(Vector2(clampf(from.x, r.position.x, r.end.x), clampf(from.y, r.position.y, r.end.y)))


## Directional targeting: the first solid cell a ray from `from` along `direction` enters within
## `reach_tiles` (measured along the ray). Returns a Vector2i, or null when the ray reaches only
## open ground. Unbreakable cells are returned too, so the caller can show them as refused.
## A ray passing exactly through a corner takes whichever cell beside the corner is solid.
static func find_target(p_map: TerrainMap, from: Vector2, direction: Vector2, reach_tiles: float) -> Variant:
	if direction.length_squared() < 1e-8:
		return null
	var dir := direction.normalized()
	var ts := float(Grid.TILE_SIZE)
	var max_t := reach_tiles * ts
	var c := Grid.world_to_cell(from)
	var sx := 1 if dir.x > 0.0 else (-1 if dir.x < 0.0 else 0)
	var sy := 1 if dir.y > 0.0 else (-1 if dir.y < 0.0 else 0)
	var t_delta_x := ts / absf(dir.x) if sx != 0 else INF
	var t_delta_y := ts / absf(dir.y) if sy != 0 else INF
	var t_max_x := INF
	if sx != 0:
		t_max_x = (((c.x + 1) * ts if sx > 0 else c.x * ts) - from.x) / dir.x
	var t_max_y := INF
	if sy != 0:
		t_max_y = (((c.y + 1) * ts if sy > 0 else c.y * ts) - from.y) / dir.y
	for i in 64:
		if minf(t_max_x, t_max_y) > max_t:
			return null
		if absf(t_max_x - t_max_y) < 1e-4:
			var side_a := c + Vector2i(sx, 0)
			var side_b := c + Vector2i(0, sy)
			var first := side_a if absf(dir.x) >= absf(dir.y) else side_b
			var second := side_b if first == side_a else side_a
			if p_map.is_solid(first):
				return first
			if p_map.is_solid(second):
				return second
			c += Vector2i(sx, sy)
			t_max_x += t_delta_x
			t_max_y += t_delta_y
		elif t_max_x < t_max_y:
			c.x += sx
			t_max_x += t_delta_x
		else:
			c.y += sy
			t_max_y += t_delta_y
		if p_map.is_solid(c):
			return c
	return null


## Inset (pixels) of the sample points line_of_reach aims at inside the target cell.
const REACH_SAMPLE_INSET := 3.0


## True when some part of `cell` can be reached in a straight line from `from` without crossing
## another solid cell. Tries the centre, the edge midpoints and the corners (inset slightly), so
## a wall face that Rascal can see is mineable even when the line to its centre clips a
## neighbouring corner, but anything behind another solid cell never is.
static func line_of_reach(p_map: TerrainMap, from: Vector2, cell: Vector2i) -> bool:
	var rect := Grid.cell_rect(cell).grow(-REACH_SAMPLE_INSET)
	var c := rect.get_center()
	var samples := [c,
		Vector2(c.x, rect.position.y), Vector2(c.x, rect.end.y), Vector2(rect.position.x, c.y), Vector2(rect.end.x, c.y),
		rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]
	# Nearest samples first: the face toward Rascal is the likeliest to be clear.
	samples.sort_custom(func(a: Vector2, b: Vector2) -> bool: return from.distance_squared_to(a) < from.distance_squared_to(b))
	for point: Vector2 in samples:
		if _clear_line(p_map, from, point, cell):
			return true
	return false


## Grid walk (DDA) from `from` to `to` (a point inside `cell`). False if it crosses a solid cell
## before reaching `cell`. A line passing exactly through a corner is blocked only when both
## cells beside that corner are solid, so it can slip round one corner but never through a pinch.
static func _clear_line(p_map: TerrainMap, from: Vector2, to: Vector2, cell: Vector2i) -> bool:
	var ts := float(Grid.TILE_SIZE)
	var p := from / ts
	var q := to / ts
	var c := Vector2i(floori(p.x), floori(p.y))
	var start := c
	var d := q - p
	var sx := 1 if d.x > 0.0 else (-1 if d.x < 0.0 else 0)
	var sy := 1 if d.y > 0.0 else (-1 if d.y < 0.0 else 0)
	var t_delta_x := absf(1.0 / d.x) if sx != 0 else INF
	var t_delta_y := absf(1.0 / d.y) if sy != 0 else INF
	var t_max_x := ((c.x + 1 - p.x) if sx > 0 else (p.x - c.x)) * t_delta_x if sx != 0 else INF
	var t_max_y := ((c.y + 1 - p.y) if sy > 0 else (p.y - c.y)) * t_delta_y if sy != 0 else INF
	var limit := absi(cell.x - c.x) + absi(cell.y - c.y) + 2
	for i in limit:
		if c == cell:
			return true
		if c != start and p_map.is_solid(c):
			return false
		if absf(t_max_x - t_max_y) < 1e-6:
			var side_a := c + Vector2i(sx, 0)
			var side_b := c + Vector2i(0, sy)
			if side_a == cell or side_b == cell:
				return true
			if p_map.is_solid(side_a) and p_map.is_solid(side_b):
				return false
			c += Vector2i(sx, sy)
			t_max_x += t_delta_x
			t_max_y += t_delta_y
		elif t_max_x < t_max_y:
			c.x += sx
			t_max_x += t_delta_x
		else:
			c.y += sy
			t_max_y += t_delta_y
	return c == cell
