class_name InteriorLightLayer
extends Control
## Environmental lights of an illustrated interior (InteriorLightDef): soft radial sprites added
## over the art, below the cursor glow. Sized and placed by InteriorView over the art rect.

const DEFAULT_FALLOFF := preload("res://assets/fx/fx_firelight_soft.png")

var lights: Array[InteriorLightDef] = []
var variant: StringName = &"day"
var source_size := Vector2(1670, 942)
## When false, lights are drawn without flicker (reduced effects).
var animate := true

var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func any_lit() -> bool:
	for l in lights:
		if l.intensity_for(variant) > 0.0:
			return true
	return false


func _process(delta: float) -> void:
	_time += delta
	if any_lit():
		queue_redraw()


func _draw() -> void:
	if size.x <= 0.0:
		return
	var k := size.x / source_size.x
	for l in lights:
		var amount := l.intensity_for(variant)
		if amount <= 0.0:
			continue
		if animate and l.flicker > 0.0:
			var wobble := 0.55 * sin(_time * TAU * l.flicker_speed) + 0.3 * sin(_time * TAU * l.flicker_speed * 2.3 + 1.7) + 0.15 * sin(_time * TAU * l.flicker_speed * 5.1)
			amount *= 1.0 - l.flicker * (0.5 + 0.5 * wobble)
		var tex := l.texture if l.texture != null else DEFAULT_FALLOFF
		var r := l.radius * k
		draw_texture_rect(tex, Rect2(l.position * k - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(l.colour, clampf(amount, 0.0, 1.0)))
