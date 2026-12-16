extends Node2D
## A static test character for the D-scale captures (capture_d_scale.gd): draws one character
## through CharacterSprites (so it follows the D facings and actor scale) and casts a dynamic
## shadow like Rascal. Origin at its feet.

var character := &"kobold_runt"
var facing: int = FacingDir.DOWN


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group(&"casts_shadow")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	CharacterSprites.draw_character(self, character, facing, Vector2.ZERO)


func shadow_caster_info() -> Dictionary:
	return CharacterSprites.shadow_caster_info(character, facing, global_position)
