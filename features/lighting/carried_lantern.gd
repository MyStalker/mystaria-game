class_name CarriedLantern
extends Node2D
## A light Rascal carries (an item with LightItemDef numbers): its art, its little flame and a
## warm PointLight2D with soft rock shadows. A light source for LightField (group
## &"light_source"), so the tiles round him are lit and can be seen, and every actor near him
## casts a shadow away from it.
##
## Two of these ride on Rascal (R4: "activate a lantern as an item in your hotbar, you don't need
## an off hand slot for it. You do need an off hand slot for a torch."):
##   SOURCE_LANTERN  the lantern he carries (ToolBelt.carried_lantern), hung at his belt on the
##                   pickaxe-hand side; lit while its shutter is open (hotbar button or L)
##   SOURCE_OFF_HAND the torch held in his off hand; always burning while held
##
## Child of Rascal; follows his facing (the off hand is the side away from the pickaxe hand).

const CAVE_LIB_SPRITE := &"oil_lantern"
const SOURCE_LANTERN := &"lantern"
const SOURCE_OFF_HAND := &"off_hand"
## Torch art in his hand (placeholder: the wall torch cut from its bracket) and its flame.
const TORCH_ART := "res://assets/ui/placeholders/torch_item.png"
const TORCH_FLAME := &"flame_torch"
## Torch art height in his hand, world pixels.
const TORCH_HEIGHT := 15.0
## Where the lantern hangs at his belt, relative to the off hand: on the other side, lower.
const BELT_FROM_HAND := Vector2(-0.8, 0.0)
const BELT_DROP := 4.0
## Lantern art size in his hand, as a share of the wall-hung lantern.
const ART_SCALE := 0.58
## Hand position (feet-relative) by facing; x flips with the side he leans to.
const HAND := { FacingDir.DOWN: Vector2(9, -9), FacingDir.UP: Vector2(9, -10), FacingDir.LEFT: Vector2(-7, -9), FacingDir.RIGHT: Vector2(7, -9) }

var belt: ToolBelt
var inventory: Inventory
var rascal: Rascal
var source: StringName = SOURCE_LANTERN
var light: PointLight2D
var _art: Texture2D
var _flames: Array[Texture2D] = []
var _t := 0.0
var _hand := Vector2(9, -9)


func setup(p_rascal: Rascal, p_belt: ToolBelt, p_inventory: Inventory = null, p_source: StringName = SOURCE_LANTERN) -> void:
	rascal = p_rascal
	belt = p_belt
	inventory = p_inventory
	source = p_source
	name = "CarriedLantern" if source == SOURCE_LANTERN else "CarriedTorch"
	add_to_group(&"light_source")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var lib := CaveArtLibrary.shared()
	if source == SOURCE_OFF_HAND:
		if ResourceLoader.exists(TORCH_ART):
			_art = load(TORCH_ART)
		if lib.has(&"wall_torch"):
			_flames = lib.flame_frames(TORCH_FLAME)
	elif lib.has(CAVE_LIB_SPRITE):
		_art = lib.texture(CAVE_LIB_SPRITE)
		_flames = lib.flame_frames(&"flame_lantern")
	light = PointLight2D.new()
	light.name = "Light"
	light.texture = LightLook.falloff_texture()
	LightLook.apply_shadow(light)
	add_child(light)
	for sig in _signals():
		sig.connect(_refresh)
	_refresh()


func _signals() -> Array[Signal]:
	var out: Array[Signal] = []
	if belt != null:
		out.append_array([belt.off_hand_changed, belt.lantern_changed])
	if inventory != null:
		out.append(inventory.changed)
		if inventory.shimmer != null:
			out.append(inventory.shimmer.changed)
	return out


func _exit_tree() -> void:
	for sig in _signals():
		if sig.is_connected(_refresh):
			sig.disconnect(_refresh)


func item() -> LightItemDef:
	if belt == null:
		return null
	return belt.carried_lantern(inventory) if source == SOURCE_LANTERN else belt.off_hand_light()


## Giving light now: the lantern's shutter is open, or a torch is held.
func _on() -> bool:
	if belt == null:
		return false
	return belt.lit_lantern(inventory) != null if source == SOURCE_LANTERN else belt.light_on()


func _refresh() -> void:
	var it := item()
	visible = it != null
	light.visible = _on()
	if it != null:
		light.color = it.light_color
		light.texture_scale = LightLook.texture_scale_for(it.light_radius_tiles)
	queue_redraw()


func _process(delta: float) -> void:
	if rascal == null:
		return
	_t += delta
	var f: int = rascal.facing
	var h: Vector2 = HAND.get(f, Vector2(9, -9))
	if f == FacingDir.DOWN or f == FacingDir.UP:
		# Off hand: the side away from the pickaxe hand.
		h.x = -h.x if not rascal.facing_left else h.x
	if source == SOURCE_LANTERN:
		# Hung at the belt on the other side from the off hand, a little lower.
		h = Vector2(h.x * BELT_FROM_HAND.x, h.y + BELT_DROP)
	if h != _hand:
		_hand = h
		queue_redraw()
	show_behind_parent = f == FacingDir.UP
	light.position = _hand
	var it := item()
	if it != null and light.visible:
		var n := sin(_t * 8.1) * 0.5 + sin(_t * 13.7 + 1.3) * 0.3 + sin(_t * 2.3) * 0.2
		light.energy = it.light_energy * (0.94 + 0.05 * n)
		if _flames.size() > 0:
			queue_redraw()


func _draw() -> void:
	if _art == null or item() == null:
		draw_rect(Rect2(_hand + Vector2(-3, -4), Vector2(6, 8)), Color(0.95, 0.72, 0.36))
		return
	var lib := CaveArtLibrary.shared()
	if source == SOURCE_OFF_HAND:
		_draw_torch(lib)
		return
	var size := lib.world_size(CAVE_LIB_SPRITE) * ART_SCALE
	# The handle ring sits in his hand, the body hangs below it.
	var top_left := _hand + Vector2(-size.x * 0.5, -size.y * 0.25)
	draw_texture_rect(_art, Rect2(top_left, size), false)
	if _on() and _flames.size() > 0:
		var tex := _flames[int(_t * 7.0) % _flames.size()]
		var fs := lib.flame_world_size(&"flame_lantern") * ART_SCALE * 0.5
		var c := top_left + Vector2(size.x * 0.5, size.y * 0.55)
		draw_texture_rect(tex, Rect2(c - Vector2(fs.x * 0.5, fs.y * 0.9), fs), false)


## The torch upright in his fist, its flame on top.
func _draw_torch(lib: CaveArtLibrary) -> void:
	var tsz := _art.get_size()
	var size := Vector2(TORCH_HEIGHT * tsz.x / tsz.y, TORCH_HEIGHT)
	var top_left := _hand + Vector2(-size.x * 0.5, -size.y * 0.6)
	draw_texture_rect(_art, Rect2(top_left, size), false)
	if _on() and _flames.size() > 0:
		var tex := _flames[int(_t * 7.0) % _flames.size()]
		var fs := lib.flame_world_size(TORCH_FLAME) * 0.6
		var c := top_left + Vector2(size.x * 0.5, size.y * 0.12)
		draw_texture_rect(tex, Rect2(c - Vector2(fs.x * 0.5, fs.y * 0.9), fs), false)


# --- Light source (LightField) -------------------------------------------------------------

## Where the light is traced from: his feet. The lantern art and its glow swap hands as he turns,
## but which tiles are lit must not change just because he faced the other way.
func light_origin() -> Vector2:
	return global_position


func light_height() -> float:
	var it := item()
	return it.light_height_px if it != null else 16.0


func light_radius_tiles() -> float:
	var it := item()
	return it.light_radius_tiles if it != null else 0.0


func light_is_on() -> bool:
	return is_inside_tree() and _on()
