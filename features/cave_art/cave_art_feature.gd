class_name CaveArtFeature
extends Node
## Painted cave environment for underground expeditions, and its floor, walls and trim in the hub
## and practice room (walkable v0 of Morrie's approved cave
## set). Presentation only: the TerrainMap, collision, navigation, excavation, visibility,
## structure and combat are untouched and stay authoritative.
##
## Layers, bottom to top:
## - CaveGroundView (under the tiles): compacted-earth and slate floor, rock tops;
## - TerrainView tiles: art hidden for the terrain the painted layers draw (collision kept);
##   rubble, roots and anything else keep their own tile art;
## - CaveDecalView: floor details, the alcove pool, mud, rails;
## - CaveWallView: far-wall faces, stone-to-earth joins, wall ends, ore seams;
## - CaveWallTrimView: Morrie's dirt-wall lip along exposed earth rock tops, elbows at the turns;
## - props and lights under World/Props (y-sorted with Rascal), from CaveDressingPlan;
## - a gentle CanvasModulate so the amber lights read; the HUD is not affected.
##
## `-- --classic-cave` turns the whole layer off (placeholder art) for comparison.
## See docs/CAVE_ART.md.

const CLASSIC_FLAG := "--classic-cave"
## Overall cave dimming so the lights read. 1.0 = none.
const AMBIENT := Color(0.80, 0.78, 0.83)
## Hand-made rooms that get the painted floor, walls and trim, but no cave props, lights or dimming.
const ROOM_KINDS: Array[StringName] = [&"hub", &"sandbox"]

static var enabled := true

var context: WorldContext
var library: CaveArtLibrary
var plan: CaveDressingPlan
var ground: CaveGroundView
var walls: CaveWallView
var ore_faces: CaveOreFaceView
var trim: CaveWallTrimView
var decal_view: CaveDecalView
var art_root: Node2D
var prop_nodes: Array[Sprite2D] = []
var light_nodes: Array[CaveLight] = []
var ambient: CanvasModulate


static func is_active_for(kind: StringName) -> bool:
	return enabled and (kind == &"underground" or ROOM_KINDS.has(kind)) and not OS.get_cmdline_user_args().has(CLASSIC_FLAG)


func setup(p_context: WorldContext) -> void:
	context = p_context
	if not is_active_for(context.kind):
		queue_free()
		return
	name = "CaveArt"
	add_to_group(&"cave_art")
	library = CaveArtLibrary.shared()
	var map := context.terrain
	var is_room := ROOM_KINDS.has(context.kind)
	# Rooms keep an empty plan: the stations and obstacles are their dressing.
	plan = CaveDressingPlan.new() if is_room else CaveDressingPlan.build(map)
	plan.map = map
	var tv := context.terrain_view

	ground = CaveGroundView.new()
	ground.setup(map, library)
	tv.add_child(ground)
	tv.move_child(ground, 0)
	tv.hide_tile_art(CaveGroundView.painted_terrain_ids())

	decal_view = CaveDecalView.new()
	decal_view.setup(map, plan, library)
	tv.add_child(decal_view)

	walls = CaveWallView.new()
	walls.setup(map, ground, library)
	tv.add_child(walls)
	ore_faces = CaveOreFaceView.new()
	ore_faces.setup(map, walls)
	ore_faces.visible = not walls.classic_coal
	walls.add_child(ore_faces)
	trim = CaveWallTrimView.new()
	trim.setup(map, ground, walls)
	tv.add_child(trim)

	art_root = Node2D.new()
	art_root.name = "CaveArtOccluders"
	context.world.add_child(art_root)

	var props_parent: Node2D = context.world.get_node("Props")
	for entry in plan.props:
		var s := _make_prop(entry)
		props_parent.add_child(s)
		prop_nodes.append(s)
	for entry in plan.lights:
		var l := CaveLight.new()
		l.setup(entry, map, library, art_root)
		props_parent.add_child(l)
		light_nodes.append(l)

	if not is_room:
		ambient = CanvasModulate.new()
		ambient.name = "CaveAmbient"
		ambient.color = AMBIENT
		context.world.add_child(ambient)

	map.cell_changed.connect(_on_cell_changed)
	Events.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)
	DScaleDemo.attach(context, self)


func _make_prop(entry: Dictionary) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "CaveProp_%s" % entry.sprite
	s.texture = library.texture(entry.sprite)
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.scale = Vector2.ONE / library.ppu_of(entry.sprite)
	s.offset = -library.pivot(entry.sprite) * Vector2(s.texture.get_size())
	s.flip_h = entry.flip
	if entry.flip:
		# flip_h mirrors around the texture centre; keep the pivot on the ground contact.
		s.offset.x = -(1.0 - library.pivot(entry.sprite).x) * s.texture.get_width()
	s.position = entry.pos
	s.set_meta(&"cell", entry.cell)
	return s


## Props never stand inside rock: one whose cell collapses is hidden (and shown again if dug out).
func _on_cell_changed(cell: Vector2i) -> void:
	for s in prop_nodes:
		if s.get_meta(&"cell") == cell:
			s.visible = not context.terrain.is_solid(cell)


func _on_world_ready(ctx: WorldContext) -> void:
	if ctx != context:
		return
	for node in context.world.get_node("Props").get_children():
		if node is ExitDoor:
			node.set_art(library.texture(&"exit_frame"), library.world_size(&"exit_frame"),
					library.pivot(&"exit_frame"), Vector2(0, Grid.TILE_SIZE * 0.5 - 2))


## World position of each landmark, for captures and tests.
func landmarks() -> Dictionary:
	var out := {}
	var md := context.terrain.metadata
	out["spawn"] = Grid.cell_to_world(md.get("spawn_cell", Vector2i.ZERO))
	if md.has("exit_cell"):
		out["exit"] = Grid.cell_to_world(md.exit_cell)
	if plan.torch_cell.x >= 0:
		out["torch"] = Grid.cell_to_world(plan.torch_cell)
	if plan.pool_cell.x >= 0:
		out["pool"] = Grid.cell_to_world(plan.pool_cell)
	if plan.alcove_room >= 0:
		out["alcove"] = Grid.cell_to_world(md.rooms[plan.alcove_room].centre)
	if plan.mine_room >= 0:
		out["mine"] = Grid.cell_to_world(md.rooms[plan.mine_room].centre)
	return out
