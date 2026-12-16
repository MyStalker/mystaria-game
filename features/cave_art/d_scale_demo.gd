class_name DScaleDemo
extends Node
## Morrie's D-scale demo (2026-12-15), behind flags so nothing changes project-wide:
##   -- --d-art      high-detail cave textures (CaveArtLibrary.d_detail()), the wide clean face in
##                   place of the stone-to-earth join, and the 384x384 Rascal and runt facings
##   -- --d-spacing  D cell spacing: underground, cells show about 42.7 units apart instead of 32
##                   while actors keep their current draw size, as a presentation change only
##   -- --d-scale    both
##
## D spacing never touches Grid.TILE_SIZE, the map, collision, movement, reach, line of sight,
## lighting or fog. It is drawn as: the cave camera zooms in by SPACING (so the world, its cells,
## props and fixed lights all show 4/3 larger), and actors (every character drawn through
## CharacterSprites, with their shadows) and what Rascal carries (his lantern and its light) draw
## at 1 / SPACING, so on screen they stay exactly their current size. Seen from the screen that is
## the same picture as cells 42.7 world units apart with unchanged actors and camera.
## Side effects to read the captures by: fewer cells fit on screen, and Rascal covers a cell in
## the same time as before, so he looks a little slower against the bigger cells.

const ART_FLAG := "--d-art"
const SPACING_FLAG := "--d-spacing"
const BOTH_FLAG := "--d-scale"
## D cell spacing over the current one (42.67 / 32).
const SPACING := 4.0 / 3.0

## Overrides for captures and tests: -1 follows the command line, 0 off, 1 on.
static var art_override := -1
static var spacing_override := -1

var context: WorldContext
var _camera_set := false


static func art_on() -> bool:
	if art_override >= 0:
		return art_override == 1
	var args := OS.get_cmdline_user_args()
	return args.has(ART_FLAG) or args.has(BOTH_FLAG)


static func spacing_on() -> bool:
	if spacing_override >= 0:
		return spacing_override == 1
	var args := OS.get_cmdline_user_args()
	return args.has(SPACING_FLAG) or args.has(BOTH_FLAG)


## Attaches the demo to an underground world (called by CaveArtFeature). Does nothing unless a
## D flag is on.
static func attach(p_context: WorldContext, parent: Node) -> DScaleDemo:
	if not art_on() and not spacing_on():
		return null
	var d := DScaleDemo.new()
	d.name = "DScaleDemo"
	d.context = p_context
	parent.add_child(d)
	return d


func _ready() -> void:
	CharacterSprites.use_detail = art_on()
	CharacterSprites.actor_scale = 1.0 / SPACING if spacing_on() else 1.0
	_apply()


func _exit_tree() -> void:
	CharacterSprites.use_detail = false
	CharacterSprites.actor_scale = 1.0
	var cam := _camera()
	if cam != null and _camera_set:
		cam.zoom_factor = 1.0
	_apply_carried(1.0)


func _process(_delta: float) -> void:
	_apply()


func _apply() -> void:
	var cam := _camera()
	if cam != null and spacing_on() and not _camera_set:
		cam.zoom_factor = SPACING
		_camera_set = true
	_apply_carried(CharacterSprites.actor_scale)


## Rascal's visual draws through CharacterSprites (already scaled); what he carries (child nodes
## such as the lantern and its light) is scaled here. His collision shape is never touched.
func _apply_carried(s: float) -> void:
	var rascal := _rascal()
	if rascal == null:
		return
	var visual := rascal.get_node_or_null(^"Visual") as CanvasItem
	if visual != null and CharacterSprites.use_detail:
		# The D facings are 384 px drawn about 33 world px tall: filter them smoothly.
		visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for child in rascal.get_children():
		if child is Node2D and child.name != &"Visual" and not child is CollisionShape2D \
				and not child is CollisionObject2D and not child is Camera2D:
			(child as Node2D).scale = Vector2.ONE * s


func _camera() -> FollowCamera:
	if context == null or context.world == null:
		return null
	return context.world.get(&"camera") as FollowCamera


func _rascal() -> Node:
	if context == null or context.world == null:
		return null
	return context.world.get(&"rascal") as Node
