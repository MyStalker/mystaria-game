class_name CraftStepChip
extends Control
## One chip of the step bar (S09, native 1080p): operation icon (E family placeholder), step name,
## and the grade letter once the step is done. Pending chips are grey, the current one has a
## bright ivory outline, finished ones fill with their grade colour, and an F goes dark with a
## cross. The letter always accompanies the colour. A pending chip carries a small pip with the
## best grade still possible; the reason is on hover.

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
	custom_minimum_size = UiTokens.CRAFT_STEP_CHIP
	mouse_filter = Control.MOUSE_FILTER_STOP


## The fill colour: the grade colour once resolved, grey while pending.
func fill_colour() -> Color:
	if status == CraftChainEntry.Status.FAILED:
		return grades.colour(CraftGrade.F)
	if status == CraftChainEntry.Status.DONE or status == CraftChainEntry.Status.HELD:
		return grades.colour(grade)
	return grades.colour_pending.darkened(0.45)


## A failed chip carries a cross beside its F, so failure never reads by colour alone.
func has_cross() -> bool:
	return status == CraftChainEntry.Status.FAILED


## The letter shown on the chip ("" while pending).
func letter() -> String:
	if status == CraftChainEntry.Status.FAILED:
		return "F"
	if status == CraftChainEntry.Status.DONE or status == CraftChainEntry.Status.HELD:
		return CraftGrade.letter(grade)
	return ""


func _make_custom_tooltip(for_text: String) -> Object:
	return CraftSkin.tooltip(title + "\n" + for_text) if for_text != "" else null


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var fill := fill_colour()
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(10)
	box.border_color = Color(UiTokens.NOURISHMENT.darkened(0.3), 0.9)
	box.set_border_width_all(1)
	if current:
		box.set_border_width_all(3)
		box.border_color = UiTokens.IVORY
	elif status == CraftChainEntry.Status.HELD:
		box.border_color = Color(UiTokens.NIGHT, 0.6)
	draw_style_box(box, rect)
	var ink := UiTokens.INK if fill.get_luminance() > 0.45 else UiTokens.IVORY
	var font := UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD)
	var dim := UiTheme.ui_font()
	var icon_r := 16.0
	CraftSkin.draw_operation(self, Vector2(UiTokens.SPACE_M + icon_r, size.y * 0.5), icon_r, operation, ink)
	var text_x := UiTokens.SPACE_M + icon_r * 2.0 + UiTokens.SPACE_S
	var text_w := size.x - text_x - 46.0
	draw_string(font, Vector2(text_x, size.y * 0.5 - 2), title, HORIZONTAL_ALIGNMENT_LEFT, text_w, UiTokens.FONT_BODY, ink)
	var sub := ""
	match status:
		CraftChainEntry.Status.HELD: sub = "already made"
		CraftChainEntry.Status.ACTIVE: sub = "in progress"
		CraftChainEntry.Status.FAILED: sub = "failed"
		CraftChainEntry.Status.DONE: sub = "done"
		CraftChainEntry.Status.PENDING: sub = "next" if current else ""
	if sub != "":
		draw_string(dim, Vector2(text_x, size.y * 0.5 + UiTokens.FONT_DENSE + 2), sub, HORIZONTAL_ALIGNMENT_LEFT, text_w,
				UiTokens.FONT_DENSE, Color(ink, 0.8))
	var l := letter()
	if l != "":
		var fs := UiTokens.FONT_TITLE + 4
		var lx := size.x - 40.0
		if has_cross():
			# F: a cross behind the letter, never colour alone.
			var c := Vector2(lx + 18, size.y * 0.5)
			draw_line(c + Vector2(-15, -15), c + Vector2(15, 15), Color(UiTokens.HEALTH, 0.9), 3.0, true)
			draw_line(c + Vector2(-15, 15), c + Vector2(15, -15), Color(UiTokens.HEALTH, 0.9), 3.0, true)
		draw_string(UiTheme.ui_font(UiTheme.WGHT_BOLD), Vector2(lx, size.y * 0.5 + fs * 0.36), l, HORIZONTAL_ALIGNMENT_CENTER, 36, fs, ink)
	elif pip_grade >= CraftGrade.C and (status == CraftChainEntry.Status.PENDING or status == CraftChainEntry.Status.ACTIVE):
		# Small pip: the best grade still possible here.
		var side := 24.0
		CraftSkin.draw_grade(self, Rect2(Vector2(size.x - side - 10.0, 10.0), Vector2(side, side)), pip_grade)
