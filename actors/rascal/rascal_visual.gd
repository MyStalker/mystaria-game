extends Node2D
## Placeholder Rascal art drawn with primitives, using the colours of Stalker's reference
## (charcoal-purple fur, cream chest and muzzle, soft grey shading, pale spots, big striped tail).
## Origin is at his feet. Shows a facing-toward-camera and a facing-away pose, mirrored
## horizontally, with a walk bob and tail sway (sprite transformations rather than skeletal
## animation, per Stage 3 direction). Replace with illustrated sprites later; keep the four
## properties below as the interface Rascal drives.

var facing: int = 0  # Rascal.Facing
var facing_left := false
var moving := false
var sprinting := false

const CHARCOAL := Color("3b3340")
const CHARCOAL_DARK := Color("2a2430")
const CREAM := Color("f3ede6")
const GREY := Color("aaa3b0")
const SPOT := Color("cfc8d3")
const EYE := Color("4a4450")
const PINK := Color("d9828d")

var _t := 0.0
var _bob := 0.0
var _sway := 0.0


func _process(delta: float) -> void:
	var target := 0.0
	if moving:
		_t += delta * (16.0 if sprinting else 11.0)
		target = absf(sin(_t)) * (3.0 if sprinting else 2.0)
	else:
		_t += delta * 2.0
	_bob = lerpf(_bob, target, clampf(delta * 20.0, 0.0, 1.0))
	_sway = sin(_t * (0.5 if moving else 1.0)) * (2.5 if moving else 1.2)
	queue_redraw()


func _draw() -> void:
	var f := -1.0 if facing_left else 1.0
	var away := facing == 1
	var lift := Vector2(0, -_bob)
	_ellipse(Vector2.ZERO, Vector2(11, 4), Color(0, 0, 0, 0.35))
	if not away:
		_draw_tail(lift, f, false)
	# Legs: charcoal with cream paws.
	for side in [-1.0, 1.0]:
		_tuft(Vector2(4 * side, -5) + lift, 3.4, CHARCOAL, 10, 0.12)
		_ellipse(Vector2(4 * side, -1.2) + lift, Vector2(3.2, 1.8), CREAM)
	# Body: charcoal fluff; cream ruff and belly when facing the camera.
	_tuft(Vector2(0, -13) + lift, 7.5, CHARCOAL, 18, 0.1)
	if not away:
		_tuft(Vector2(0.5 * f, -11.5) + lift, 4.6, CREAM, 14, 0.12)
		_tuft(Vector2(0, -18) + lift, 5.2, CREAM, 16, 0.14)  # chest ruff
		draw_circle(Vector2(-5.5 * f, -14) + lift, 0.9, SPOT)
		draw_circle(Vector2(-6 * f, -11.5) + lift, 0.7, SPOT)
	else:
		for p in [Vector2(-3, -15), Vector2(2.5, -12), Vector2(-1.5, -9.5), Vector2(3, -17)]:
			draw_circle(p + lift, 0.8, SPOT)
	# Head.
	var head := Vector2(0, -26) + lift
	_draw_ears(head)
	_tuft(head, 7.0, CHARCOAL, 18, 0.1)
	if away:
		_tuft(head + Vector2(0.5, -4), 4.0, CREAM, 14, 0.18)  # cream crest seen from behind
		_draw_tail(lift, f, true)
	else:
		_ellipse(head + Vector2(0.8 * f, 1.2), Vector2(5.6, 4.8), GREY)  # grey face
		_tuft(head + Vector2(-1 * f, -5), 4.0, CREAM, 14, 0.2)  # cream fluffy crest
		_tuft(head + Vector2(-5.5 * f, 4), 2.6, CREAM, 8, 0.2)  # cheek fluff
		_ellipse(head + Vector2(3.5 * f, 3.2), Vector2(3.6, 2.4), CREAM)  # muzzle
		for side in [-1.0, 1.0]:
			var eye := head + Vector2(side * 2.6 + f * 0.8, -0.2)
			draw_circle(eye, 1.9, EYE)
			draw_circle(eye + Vector2(-0.5, -0.6), 0.7, Color.WHITE)  # sparkle
		draw_circle(head + Vector2(6 * f, 2.4), 0.6, CHARCOAL_DARK)  # nose
		draw_line(head + Vector2(1.5 * f, 4.6), head + Vector2(4.5 * f, 4.6), PINK, 1.0)
		draw_circle(head + Vector2(-3.5 * f, -3), 0.6, SPOT)


## Big striped tail: a plume of overlapping tufts along an S-curve that rises above Rascal's
## head on the side opposite his facing, in charcoal / cream / grey bands with a cream tip.
## From behind it is drawn in front, covering his back.
func _draw_tail(lift: Vector2, f: float, in_front: bool) -> void:
	var side := -f
	var n := 22
	for i in n:
		var t := float(i) / (n - 1)
		var x := side * (5.0 + 13.0 * sin(t * PI * 0.9) - 4.0 * t) + side * _sway * t
		var y := -5.0 - 40.0 * t
		if in_front:
			x *= 0.9
		var r := 3.5 + 4.0 * sin(clampf(t * 1.15, 0.0, 1.0) * PI * 0.85)
		var band := int(t * 6.0)
		var col := CHARCOAL if band % 2 == 0 else CREAM
		if t > 0.86:
			col = CREAM
		_tuft(Vector2(x, y) + lift, r, col, 14, 0.14)
		if col == CHARCOAL and i % 2 == 0:
			_tuft(Vector2(x - side * r * 0.45, y + 0.5) + lift, r * 0.35, GREY.darkened(0.35), 8, 0.15)


func _draw_ears(head: Vector2) -> void:
	for side in [-1.0, 1.0]:
		_poly([Vector2(4 * side, -1), Vector2(12 * side, -6), Vector2(6 * side, -5.5)], head, CHARCOAL_DARK)
		_poly([Vector2(2.5 * side, -4.5), Vector2(6 * side, -12), Vector2(1 * side, -6.5)], head, CHARCOAL_DARK)


## A fluffy blob: a polygon whose radius alternates to make fur tufts.
func _tuft(center: Vector2, radius: float, color: Color, spikes: int, roughness: float) -> void:
	var pts := PackedVector2Array()
	var n := spikes * 2
	for i in n:
		var a := TAU * i / n + 0.3
		var r := radius * (1.0 + roughness if i % 2 == 0 else 1.0 - roughness * 0.4)
		pts.append(center + Vector2(cos(a) * r, sin(a) * r * 0.95))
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
