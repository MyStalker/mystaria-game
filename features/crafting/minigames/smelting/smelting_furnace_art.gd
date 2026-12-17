class_name SmeltingFurnaceArt
extends Node2D
## The painted front-facing furnace (assets/crafting/smelt_furnace/, approved pilot) behind the
## smelting minigame's simulation drawing. Presentation only: nothing here changes how smelting
## plays. Drawn behind SmeltingView (show_behind_parent), in master-canvas pixels: the node is
## placed and scaled so one local unit is one master pixel, so every cropped layer sits at its
## manifest origin and the light-response map lines up (lit_art.gdshader).
##
## Layers here: upper chamber back, fuel-bed back, frame (with its transparent cutouts), the open
## stoking port insert (SmeltingExtrasArt). The
## view then draws the crucible, coal, ash and flames, and on top of those the divider and the
## lower lip (front pieces, see SmeltingView), then the interface.
##
## Firelight: four soft lights through the pack's light-response map, tinted by the fire's
## colour and scaled by its strength; the two bed lights follow how much heat each half of the
## bed holds (local fuel), so an uneven fire lights the brick unevenly.

const DIR := "res://assets/crafting/smelt_furnace/"
const MASTER := Vector2(1086, 1448)
## Gameplay regions in master px (manifest gameplay_regions_source, half-open).
const UPPER := Rect2(154, 333, 779, 447)
const LOWER := Rect2(137, 826, 810, 521)
const DIVIDER_ORIGIN := Vector2(99, 780)
const LIP_ORIGIN := Vector2(113, 1347)
## Attachment points (manifest, approximate).
const BELLOWS_INLET := Vector2(75, 746)
const CHIMNEY := Vector2(550, 100)
## Cold ambient: the soot-dark brick stays readable with the fire out.
const AMBIENT := 0.9
const SHADER := preload("res://features/interiors/lighting/lit_art.gdshader")
const FALLOFF := preload("res://assets/fx/fx_firelight_soft.png")

static var _textures := {}

var chamber_back: Texture2D
var fuelbed_back: Texture2D
var frame: Texture2D
var divider: Texture2D
var lip: Texture2D
var response: Texture2D
var mat: ShaderMaterial

## Lights in master px: [centre, radius, colour * intensity].
var _lights: Array = []


## True when every layer of the pack is in the project.
static func available() -> bool:
	for f in ["smelt_chamber_back", "smelt_fuelbed_back", "smelt_furnace_frame", "smelt_furnace_divider", "smelt_fuelbed_lip", "smelt_furnace_light_mask"]:
		if not ResourceLoader.exists(DIR + f + ".png"):
			return false
	return true


static func _tex(name: String) -> Texture2D:
	if not _textures.has(name):
		_textures[name] = load(DIR + name + ".png")
	return _textures[name]


func _init() -> void:
	show_behind_parent = true
	chamber_back = _tex("smelt_chamber_back")
	fuelbed_back = _tex("smelt_fuelbed_back")
	frame = _tex("smelt_furnace_frame")
	divider = _tex("smelt_furnace_divider")
	lip = _tex("smelt_fuelbed_lip")
	response = _tex("smelt_furnace_light_mask")
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("response", response)
	mat.set_shader_parameter("falloff_tex", FALLOFF)
	mat.set_shader_parameter("master_size", MASTER)
	mat.set_shader_parameter("ambient", AMBIENT)
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## Places the furnace so the master canvas fills `rect` (screen px of the parent view).
func place(rect: Rect2) -> void:
	position = rect.position
	scale = Vector2.ONE * (rect.size.x / MASTER.x)


## Screen (parent-local) point for a master point.
func to_view(p: Vector2) -> Vector2:
	return position + p * scale.x


func to_view_rect(r: Rect2) -> Rect2:
	return Rect2(to_view(r.position), r.size * scale.x)


## Sets the firelight from the fire's state: `glow` its colour, `strength` 0..1, `heat_left` and
## `heat_right` 0..1 how much burning coal each half of the bed holds, `crucible_glow` 0..1 how
## hot the chamber reads.
func set_fire(glow: Color, strength: float, heat_left: float, heat_right: float, crucible_glow: float) -> void:
	var bed_y := LOWER.position.y + LOWER.size.y * 0.72
	var base := Color(glow.r, glow.g, glow.b) * (0.25 + 1.1 * strength)
	_lights = [
		[Vector2(LOWER.position.x + LOWER.size.x * 0.28, bed_y), 560.0, base * (0.25 + 0.75 * heat_left)],
		[Vector2(LOWER.position.x + LOWER.size.x * 0.72, bed_y), 560.0, base * (0.25 + 0.75 * heat_right)],
		# Through the grate: the divider and the chamber's floor.
		[Vector2(MASTER.x * 0.5, UPPER.end.y + 10.0), 620.0, base * 0.55],
		# The crucible's own glow in the upper chamber.
		[Vector2(MASTER.x * 0.5, UPPER.position.y + UPPER.size.y * 0.7), 520.0, Color(glow.r, glow.g, glow.b) * 0.6 * crucible_glow],
	]
	var pos := PackedVector3Array()
	var col := PackedVector3Array()
	for l in _lights:
		pos.append(Vector3(l[0].x, l[0].y, l[1]))
		col.append(Vector3(l[2].r, l[2].g, l[2].b))
	mat.set_shader_parameter("light_pos", pos)
	mat.set_shader_parameter("light_colour", col)
	mat.set_shader_parameter("light_count", _lights.size())


## How brightly the firelight falls on a master point, as a modulate colour (front pieces the
## view draws itself: the divider and the lip). Same curve as the shader, response taken as 0.6.
func modulate_at(p: Vector2) -> Color:
	var lit := Color(0, 0, 0)
	for l in _lights:
		var q: float = clampf(p.distance_to(l[0]) / l[1], 0.0, 1.0)
		lit += l[2] * pow(1.0 - q, 2.0)
	var c := Color(AMBIENT, AMBIENT, AMBIENT) + lit * 0.6
	return Color(minf(c.r, 1.6), minf(c.g, 1.6), minf(c.b, 1.6), 1.0)


func _draw() -> void:
	draw_texture(chamber_back, UPPER.position)
	draw_texture(fuelbed_back, LOWER.position)
	draw_texture(frame, Vector2.ZERO)
	# Morrie's open stoking port (10 smelt extras, candidate trial placement) on the lower left
	# wall, lit like the frame. The upper bellows inlet is untouched.
	var port := SmeltingExtrasArt.port()
	if port[0] != null:
		draw_texture_rect(port[0], port[1], false)
