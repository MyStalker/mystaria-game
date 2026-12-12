extends Node2D
## Rascal's body: the four-way character sprite `char_rascal_<facing>` (placeholder art until his
## final design lands, see assets/characters/README.md) with a light walk bob (sprite
## transformation rather than skeletal animation, per Stage 3 direction). Origin is at his feet.
## Keep the properties below as the interface Rascal drives; equipment layers belong in here.

const CHARACTER := &"rascal"

var facing: int = FacingDir.DOWN:
	set(v):
		if v != facing:
			facing = v
			queue_redraw()
## Last horizontal side Rascal leaned toward (the pickaxe hand uses it when facing up or down).
var facing_left := false
var moving := false
var sprinting := false

var _t := 0.0
var _bob := 0.0


func _process(delta: float) -> void:
	var target := 0.0
	if moving:
		_t += delta * (16.0 if sprinting else 11.0)
		target = absf(sin(_t)) * (3.0 if sprinting else 2.0)
	var before := _bob
	_bob = lerpf(_bob, target, clampf(delta * 20.0, 0.0, 1.0))
	if absf(_bob - before) > 0.001:
		queue_redraw()


func _draw() -> void:
	CharacterSprites.draw_character(self, CHARACTER, facing, Vector2.ZERO, Color.WHITE, false, _bob)
