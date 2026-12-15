class_name CraftStepChip
extends Control
## One chip of the step bar: icon, step name, and the grade letter once the step is done.
## Pending chips are grey, the current one has a bright outline, finished ones fill with their
## grade colour, and an F goes dark with a cross. The letter is always shown with the colour.

var title: String = ""
var operation: StringName = &""
var status: CraftChainEntry.Status = CraftChainEntry.Status.PENDING
var grade: int = CraftGrade.NONE
## True for the step to do next.
var current: bool = false
## Best grade still possible on a pending chip (NONE hides the pip).
var pip_grade: int = CraftGrade.NONE
var grades: CraftGradesConfig


func _init() -> void:
	custom_minimum_size = Vector2(150, 58)
	mouse_filter = Control.MOUSE_FILTER_STOP


## The fill colour: the grade colour once resolved, grey while pending.
func fill_colour() -> Color:
	if status == CraftChainEntry.Status.FAILED:
		return grades.colour(CraftGrade.F)
	if status == CraftChainEntry.Status.DONE or status == CraftChainEntry.Status.HELD:
		return grades.colour(grade)
	return grades.colour_pending.darkened(0.45)


## The letter shown on the chip ("" while pending).
func letter() -> String:
	if status == CraftChainEntry.Status.FAILED:
		return "F"
	if status == CraftChainEntry.Status.DONE or status == CraftChainEntry.Status.HELD:
		return CraftGrade.letter(grade)
	return ""


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var fill := fill_colour()
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(6)
	if current:
		box.set_border_width_all(3)
		box.border_color = Color(1, 1, 1, 0.95)
	elif status == CraftChainEntry.Status.HELD:
		box.set_border_width_all(1)
		box.border_color = Color(0, 0, 0, 0.6)
	draw_style_box(box, rect)
	var ink := Color(0.08, 0.08, 0.1) if fill.get_luminance() > 0.45 else Color(0.95, 0.95, 0.97)
	var font := get_theme_default_font()
	_draw_icon(Vector2(22, size.y * 0.5), ink)
	draw_string(font, Vector2(42, size.y * 0.5 - 4), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 80, 15, ink)
	var sub := ""
	match status:
		CraftChainEntry.Status.HELD: sub = "already made"
		CraftChainEntry.Status.ACTIVE: sub = "in progress"
		CraftChainEntry.Status.FAILED: sub = "failed"
		CraftChainEntry.Status.PENDING: sub = "next" if current else ""
	if sub != "":
		draw_string(font, Vector2(42, size.y * 0.5 + 13), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 80, 11, Color(ink, 0.75))
	var l := letter()
	if l != "":
		draw_string(font, Vector2(size.x - 34, size.y * 0.5 + 10), l, HORIZONTAL_ALIGNMENT_CENTER, 28, 28, ink)
	if status == CraftChainEntry.Status.FAILED:
		var c := Vector2(size.x - 20, size.y * 0.5)
		draw_line(c + Vector2(-13, -13), c + Vector2(13, 13), Color(0.85, 0.3, 0.3, 0.8), 2.0)
		draw_line(c + Vector2(-13, 13), c + Vector2(13, -13), Color(0.85, 0.3, 0.3, 0.8), 2.0)
	elif pip_grade >= CraftGrade.C and (status == CraftChainEntry.Status.PENDING or status == CraftChainEntry.Status.ACTIVE):
		# Small pip: the best grade still possible here.
		var centre := Vector2(size.x - 18, 16)
		draw_circle(centre, 10.0, grades.colour(pip_grade))
		draw_arc(centre, 10.0, 0.0, TAU, 20, Color(0, 0, 0, 0.6), 1.0)
		var pip_ink := Color(0.08, 0.08, 0.1) if grades.colour(pip_grade).get_luminance() > 0.45 else Color.WHITE
		draw_string(font, centre + Vector2(-10, 4.5), CraftGrade.letter(pip_grade), HORIZONTAL_ALIGNMENT_CENTER, 20, 12, pip_ink)


## Placeholder icon per operation, drawn from simple shapes.
func _draw_icon(c: Vector2, ink: Color) -> void:
	match operation:
		&"smelt":  # flame
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(8, 4), c + Vector2(4, 11), c + Vector2(-4, 11), c + Vector2(-8, 4)]), ink)
		&"cast":  # crucible
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -8), c + Vector2(10, -8), c + Vector2(6, 9), c + Vector2(-6, 9)]), ink)
		&"forge":  # hammer
			draw_rect(Rect2(c + Vector2(-10, -10), Vector2(20, 8)), ink)
			draw_rect(Rect2(c + Vector2(-2, -2), Vector2(4, 13)), ink)
		&"quench":  # drop
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(7, 2), c + Vector2(5, 8), c + Vector2(0, 11), c + Vector2(-5, 8), c + Vector2(-7, 2)]), ink)
		&"assemble":  # head on a handle
			draw_rect(Rect2(c + Vector2(-10, -9), Vector2(20, 5)), ink)
			draw_rect(Rect2(c + Vector2(-1.5, -9), Vector2(3, 20)), ink)
		_:
			draw_circle(c, 8.0, ink)
