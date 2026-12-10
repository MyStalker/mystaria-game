extends Node2D
## Placeholder Rascal art drawn with primitives, in the colours of Stalker's reference
## (charcoal-purple fur, cream belly, snout and horns, pale spots). Origin is at his feet. Shows a
## facing-toward-camera and a facing-away pose, mirrored horizontally, with a light walk bob
## (sprite transformation rather than skeletal animation, per Stage 3 direction).
## Replace with illustrated sprites later; keep the four properties below as the interface
## Rascal drives.

var facing: int = 0  # Rascal.Facing
var facing_left := false
var moving := false
var sprinting := false

const CHARCOAL := Color("3b3340")
const CHARCOAL_DARK := Color("2a2430")
const CREAM := Color("f3ede6")
const SPOT := Color("cfc8d3")
const EYE := Color("1e1a22")

var _t := 0.0
var _bob := 0.0


func _process(delta: float) -> void:
	var target := 0.0
	if moving:
		_t += delta * (16.0 if sprinting else 11.0)
		target = absf(sin(_t)) * (3.0 if sprinting else 2.0)
	_bob = lerpf(_bob, target, clampf(delta * 20.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var flip := -1.0 if facing_left else 1.0
	var away := facing == 1
	var lift := Vector2(0, -_bob)
	# Ground shadow stays on the floor.
	_ellipse(Vector2(0, 0), Vector2(10, 4), Color(0, 0, 0, 0.35))
	# Legs
	draw_rect(Rect2(Vector2(-6, -6) + lift, Vector2(4, 6)), CHARCOAL_DARK)
	draw_rect(Rect2(Vector2(2, -6) + lift, Vector2(4, 6)), CHARCOAL_DARK)
	# Body (a faint fur edge is the only hint of fluff)
	_fuzzy(Vector2(0, -13) + lift, Vector2(8, 9), CHARCOAL)
	if not away:
		_fuzzy(Vector2(0, -12) + lift, Vector2(5, 6), CREAM)
	# Head
	var head := Vector2(0, -26) + lift
	_fuzzy(head, Vector2(8, 7), CHARCOAL)
	# Horns
	_poly([Vector2(-6, -4), Vector2(-9, -12), Vector2(-3, -6)], head, CREAM)
	_poly([Vector2(6, -4), Vector2(9, -12), Vector2(3, -6)], head, CREAM)
	if away:
		# Pale spots down the back.
		for i in 3:
			draw_circle(Vector2(0, -19 + i * 4) + lift, 0.9, SPOT)
	else:
		# Snout and eyes toward the camera, offset toward the facing side.
		_ellipse(head + Vector2(2 * flip, 3), Vector2(5, 3.5), CREAM)
		for eye in [head + Vector2(-3 + flip, -1), head + Vector2(3 + flip, -1)]:
			draw_circle(eye, 1.8, CREAM)
			draw_circle(eye, 1.1, EYE)
		draw_circle(head + Vector2(2 * flip + 1, 3), 0.8, CHARCOAL_DARK)


## An ellipse with a very slight wobble along its edge, suggesting fur without drawing tufts.
func _fuzzy(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var n := 32
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + (0.05 if i % 2 == 0 else 0.0)
		pts.append(center + Vector2(cos(a) * radii.x * k, sin(a) * radii.y * k))
	draw_colored_polygon(pts, color)


func _ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)


func _poly(points: Array, offset: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for p in points:
		pts.append(p + offset)
	draw_colored_polygon(pts, color)
