class_name LightLook
## Shared look of every 2D light (wall torches, the exit lantern, Rascal's lantern), so the
## rendered glow matches the gameplay reach in LightField: the glow fades out a little past the
## lit radius, never short of it.

## Rendered glow reaches this many times the gameplay radius (the last of it is very faint).
const GLOW_REACH := 1.3
const TEXTURE_PX := 256
## Shadows behind rock keep a little of the light (deep violet, not black) and have soft edges.
const ROCK_SHADOW := Color(0.05, 0.03, 0.09, 0.72)
const ROCK_SHADOW_SMOOTH := 4.0

static var _falloff: GradientTexture2D


static func texture_scale_for(radius_tiles: float) -> float:
	return radius_tiles * GLOW_REACH * Grid.TILE_SIZE * 2.0 / TEXTURE_PX


static func apply_shadow(light: PointLight2D) -> void:
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF13
	light.shadow_filter_smooth = ROCK_SHADOW_SMOOTH
	light.shadow_color = ROCK_SHADOW


## Radial falloff: bright core, long soft tail. The lit radius sits at 1 / GLOW_REACH of it.
static func falloff_texture() -> GradientTexture2D:
	if _falloff == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.77, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
		_falloff = GradientTexture2D.new()
		_falloff.gradient = g
		_falloff.fill = GradientTexture2D.FILL_RADIAL
		_falloff.fill_from = Vector2(0.5, 0.5)
		_falloff.fill_to = Vector2(1.0, 0.5)
		_falloff.width = TEXTURE_PX
		_falloff.height = TEXTURE_PX
	return _falloff
