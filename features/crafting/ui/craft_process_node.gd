class_name CraftProcessNode
extends Button
## One node of a recipe's manufacturing process (S08; D04 step node placeholder, E operation
## icon placeholder): the operation icon in a ring, the step name, first-time XP, the recorded
## grade, completion ("already made") and bypass status (automatic, repeat from a record,
## transmute). Nodes are drawn as dark bronze-edged medallions so they read differently from the
## ivory material slots. Steps of a component made along the way carry a "for <component>" line.
## Click selects the node (Practice then practises that step).

var entry: CraftChainEntry
## The best grade made by hand so far (CraftGrade.NONE when never).
var best_grade: int = CraftGrade.NONE
## "+20 XP first time", "XP 10 of 20", "" ...
var xp_line := ""
## "Automatic", "Record B", "Already made" ...
var status_line := ""
## Name of the component recipe this step belongs to, "" for the main item.
var component := ""
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = UiTokens.CRAFT_NODE_SIZE
	focus_mode = Control.FOCUS_NONE
	flat = true
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)


func is_held() -> bool:
	return entry != null and entry.status == CraftChainEntry.Status.HELD


func _draw() -> void:
	if entry == null:
		return
	var w := size.x
	var r := UiTokens.CRAFT_NODE_ICON * 0.5
	var c := Vector2(w * 0.5, r + 6.0)
	var hovering := is_hovered()
	# Medallion: charcoal disc, bronze ring (gold when chosen), dim when already made.
	var ring := UiTokens.GOLD if chosen else (UiTokens.NOURISHMENT.darkened(0.25) if not hovering else UiTokens.NOURISHMENT)
	draw_circle(c, r + 4.0, Color(UiTokens.NIGHT, 0.95))
	draw_arc(c, r + 4.0, 0.0, TAU, 40, ring, 3.0 if chosen else 2.0, true)
	var ink := UiTokens.IVORY if not is_held() else Color(UiTokens.MIST, 0.6)
	CraftSkin.draw_operation(self, c, r * 0.72, entry.step.operation, ink)
	# Recorded grade at the ring's upper right; completion tick at its lower right.
	if best_grade >= CraftGrade.F:
		var side := UiTokens.CRAFT_GRADE_BADGE * 0.9
		CraftSkin.draw_grade(self, Rect2(c + Vector2(r * 0.55, -r - 4.0), Vector2(side, side)), best_grade)
	if is_held():
		CraftSkin.draw_status(self, c + Vector2(r + 2.0, r * 0.6), 10.0, CraftSkin.Status.READY)
	var font := UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD)
	var dim := UiTheme.ui_font()
	var y := c.y + r + 8.0 + UiTokens.FONT_BODY * 0.85
	draw_string(font, Vector2(0, y), entry.step.display_name, HORIZONTAL_ALIGNMENT_CENTER, w, UiTokens.FONT_BODY, UiTokens.IVORY)
	y += UiTokens.FONT_DENSE + 4.0
	if xp_line != "":
		draw_string(dim, Vector2(0, y), xp_line, HORIZONTAL_ALIGNMENT_CENTER, w, UiTokens.FONT_DENSE, UiTokens.GOLD)
		y += UiTokens.FONT_DENSE + 2.0
	if status_line != "":
		draw_string(dim, Vector2(0, y), status_line, HORIZONTAL_ALIGNMENT_CENTER, w, UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)


func _make_custom_tooltip(for_text: String) -> Object:
	return CraftSkin.tooltip(for_text)


## Connector between two nodes (D05 sequential, D06 branch placeholders): a line with an arrow
## head; dashed where a component's steps join the main item.
class Connector extends Control:
	var branch := false

	func _init(p_branch: bool = false) -> void:
		branch = p_branch
		custom_minimum_size = Vector2(28, UiTokens.CRAFT_NODE_SIZE.y)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := UiTokens.CRAFT_NODE_ICON * 0.5 + 6.0
		var col := Color(UiTokens.NOURISHMENT, 0.8)
		if branch:
			draw_dashed_line(Vector2(0, y), Vector2(size.x - 8, y), col, 2.0, 5.0)
		else:
			draw_line(Vector2(0, y), Vector2(size.x - 8, y), col, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - 10, y - 6), Vector2(size.x, y), Vector2(size.x - 10, y + 6)]), col)
