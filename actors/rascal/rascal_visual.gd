extends Node2D
## Placeholder Rascal art drawn with primitives. Origin is at his feet. Shows a facing-toward-camera
## and a facing-away pose, mirrored horizontally, with a light walk bob (sprite transformation
## rather than skeletal animation, per Stage 3 direction). Replace with illustrated sprites later;
## keep the four properties below as the interface Rascal drives.

var facing: int = 0:  # Rascal.Facing
	set(v):
		if v != facing:
			facing = v
			queue_redraw()
var facing_left := false:
	set(v):
		if v != facing_left:
			facing_left = v
			queue_redraw()
var moving := false
var sprinting := false

const SCALE_COLOR := Color("c8743a")
const BELLY_COLOR := Color("f0c48a")
const DARK := Color("6b3317")
const HORN := Color("efe6cf")
const EYE := Color("1b1b1b")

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
	var tail := [Vector2(-3 * flip, -6), Vector2(-12 * flip, -3), Vector2(-16 * flip, 2), Vector2(-9 * flip, -1)]
	if not away:
		_poly(tail, lift, DARK)
	# Legs
	draw_rect(Rect2(Vector2(-6, -6) + lift, Vector2(4, 6)), DARK)
	draw_rect(Rect2(Vector2(2, -6) + lift, Vector2(4, 6)), DARK)
	# Body
	_ellipse(Vector2(0, -13) + lift, Vector2(8, 9), SCALE_COLOR)
	if not away:
		_ellipse(Vector2(0, -12) + lift, Vector2(5, 6), BELLY_COLOR)
	# Head
	var head := Vector2(0, -26) + lift
	_ellipse(head, Vector2(8, 7), SCALE_COLOR)
	# Horns
	_poly([Vector2(-6, -4), Vector2(-9, -12), Vector2(-3, -6)], head, HORN)
	_poly([Vector2(6, -4), Vector2(9, -12), Vector2(3, -6)], head, HORN)
	if away:
		# Back of head and spine ridge; tail drawn last so it reads as behind-the-character view.
		for i in 3:
			_poly([Vector2(-2, -18 + i * 5), Vector2(0, -22 + i * 5), Vector2(2, -18 + i * 5)], lift, DARK)
		_poly(tail.map(func(p: Vector2) -> Vector2: return Vector2(p.x * 0.5, p.y + 2)), lift, DARK)
	else:
		# Snout and eyes toward the camera, offset toward the facing side.
		_ellipse(head + Vector2(2 * flip, 3), Vector2(5, 3.5), BELLY_COLOR)
		draw_circle(head + Vector2(-3 + flip, -1), 1.6, EYE)
		draw_circle(head + Vector2(3 + flip, -1), 1.6, EYE)
		draw_circle(head + Vector2(2 * flip + 1, 3), 0.8, DARK)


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
