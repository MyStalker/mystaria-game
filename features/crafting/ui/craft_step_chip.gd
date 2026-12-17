class_name CraftStepChip
extends Control
## One chip of the step bar (S09, native 1080p): operation icon (E family placeholder), step name,
## and the grade letter once the step is done. Pending chips are grey, the current one has a
## bright ivory outline, finished ones fill with their grade colour, and an F goes dark with a
## cross. The letter always accompanies the colour. A pending chip carries a small pip with the
## best grade still possible; the reason is on hover.
##
## Painted look (Morrie's 09 packs, Dec 17): the step chip skin (idle, or the active skin for the
## step to do next, which still gets the ivory outline so purple is never the only marker), the
## operation's 64 px badge (lit for the step in hand) and the painted grade disc. A resolved chip
## washes its grade colour over the skin. The title, the state word and the tooltip stay text.
## Without the art it draws the placeholder chip below.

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


## True while the step's badge shows lit: the step to do next or the one in hand.
func lit() -> bool:
	return current or status == CraftChainEntry.Status.ACTIVE


## True for a chip whose grade colour washes over the painted skin.
func resolved() -> bool:
	return status != CraftChainEntry.Status.PENDING and status != CraftChainEntry.Status.ACTIVE


func _draw() -> void:
	if _draw_painted():
		return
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


## The painted chip. False (nothing drawn) when the skin or the badge is missing.
func _draw_painted() -> bool:
	var skin := CraftSharedArt.nine("crafting_step_chip_active" if current else "crafting_step_chip", size.y, size.y * 0.42)
	var badge_side := size.y - UiTokens.SPACE_M * 2.0 - 4.0
	var badge := CraftSharedArt.badge(operation, lit(), badge_side)
	if skin == null or badge == null:
		return false
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(skin, rect)
	if resolved():
		# The grade colour washed over the skin (inside its painted rim), so state reads at a glance.
		var wash := StyleBoxFlat.new()
		wash.bg_color = Color(fill_colour(), 0.42)
		wash.set_corner_radius_all(int(size.y * 0.3))
		draw_style_box(wash, rect.grow(-5.0))
	if current:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = UiTokens.IVORY
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(int(size.y * 0.42))
		draw_style_box(ring, rect)
	var bx := UiTokens.SPACE_S + 2.0
	draw_texture_rect(badge, Rect2(bx, (size.y - badge_side) * 0.5, badge_side, badge_side), false)
	var ink := UiTokens.IVORY
	var font := UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD)
	var dim := UiTheme.ui_font()
	var text_x := bx + badge_side + UiTokens.SPACE_S
	var text_w := size.x - text_x - 44.0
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
				UiTokens.FONT_DENSE, Color(ink, 0.85))
	var l := letter()
	if l != "":
		# The painted grade disc (its letter is the grade; the tooltip says it in words).
		var side := 36.0
		var g := CraftGrade.F if has_cross() else grade
		CraftSkin.draw_grade(self, Rect2(Vector2(size.x - side - 10.0, (size.y - side) * 0.5), Vector2(side, side)), g)
	elif pip_grade >= CraftGrade.C and (status == CraftChainEntry.Status.PENDING or status == CraftChainEntry.Status.ACTIVE):
		var side := 24.0
		CraftSkin.draw_grade(self, Rect2(Vector2(size.x - side - 12.0, 10.0), Vector2(side, side)), pip_grade)
	return true
