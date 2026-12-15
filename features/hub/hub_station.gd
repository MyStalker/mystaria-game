class_name HubStation
extends Node2D
## One labelled placeholder station in the test hub (or a ladder/door elsewhere). Purely visual;
## it does not block movement. HubFeature decides what using it does.

const LOOKS := {
	# id: [name shown above it, prompt]
	&"cave": ["Cave entrance", "E: Enter a new cave"],
	&"restore": ["Pantry and well", "E: Eat, drink and rest up (refills health, mana, food, water)"],
	&"repair": ["Anvil", "E: Repair tools"],
	&"supports": ["Timber pile", "E: Take wooden supports"],
	&"debug": ["Test board", "E: Open the test and debug panel (F10)"],
	&"stash": ["Ore bin", "E: Empty your ore into the bin"],
	&"practice": ["Practice room", "E: Enter the practice room"],
	&"home": ["Bed", ""],
	&"surface": ["Trail to the surface", ""],
	&"way_out": ["Way out", "E: Climb back out to the hub"],
	&"hub_door": ["Back to the hub", "E: Go back to the hub"],
}

var id: StringName
var title := ""
var prompt := ""
## Second line under the name (the ore bin shows what it holds).
var note := "":
	set(v):
		if v != note:
			note = v
			queue_redraw()
var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func _init(p_id: StringName = &"") -> void:
	id = p_id
	var look: Array = LOOKS.get(id, [String(id), ""])
	title = look[0]
	prompt = look[1]
	name = "Station_" + String(id)


## Stations that only name something another feature draws (bed, signpost) cannot be used.
func usable() -> bool:
	return not prompt.is_empty()


func _draw() -> void:
	match id:
		&"cave": _draw_cave()
		&"restore": _draw_restore()
		&"repair": _draw_anvil()
		&"supports": _draw_timber()
		&"debug": _draw_board()
		&"stash": _draw_bin()
		&"practice", &"hub_door": _draw_door()
		&"way_out": _draw_ladder()
	if highlighted and usable():
		draw_rect(Rect2(-16, -22, 32, 36), Color(1, 0.95, 0.6, 0.95), false, 1.5)
	var font := ThemeDB.fallback_font
	var y := -30.0 if note.is_empty() else -38.0
	_text(font, title, y, 9, Color(1, 0.96, 0.85))
	if not note.is_empty():
		_text(font, note, y + 9.0, 7, Color(0.85, 0.9, 0.8))


func _text(font: Font, text: String, y: float, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(-w * 0.5, y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, 0.9))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _shadow() -> void:
	draw_rect(Rect2(-13, 8, 26, 5), Color(0, 0, 0, 0.3))


func _draw_cave() -> void:
	_shadow()
	draw_rect(Rect2(-15, -20, 30, 32), Color("5b5a60"))
	draw_rect(Rect2(-10, -14, 20, 26), Color("15131a"))
	draw_circle(Vector2(0, -14), 10.0, Color("15131a"))
	draw_rect(Rect2(-15, -20, 30, 4), Color("6b4a2b"))
	draw_rect(Rect2(-15, -20, 4, 32), Color("6b4a2b"))
	draw_rect(Rect2(11, -20, 4, 32), Color("6b4a2b"))


func _draw_restore() -> void:
	_shadow()
	# A barrel of water and a sack of food.
	draw_rect(Rect2(-13, -10, 12, 20), Color("7d5a3c"))
	draw_rect(Rect2(-13, -6, 12, 2), Color("4a321c"))
	draw_rect(Rect2(-13, 4, 12, 2), Color("4a321c"))
	draw_rect(Rect2(-11, -10, 8, 3), Color("3fb0c9"))
	draw_circle(Vector2(7, 3), 7.5, Color("d39a3f"))
	draw_rect(Rect2(4, -8, 6, 5), Color("b98232"))


func _draw_anvil() -> void:
	_shadow()
	draw_rect(Rect2(-6, 0, 12, 10), Color("4a4a52"))
	draw_rect(Rect2(-12, -8, 24, 8), Color("7c7c88"))
	draw_colored_polygon(PackedVector2Array([Vector2(12, -8), Vector2(18, -5), Vector2(12, -2)]), Color("7c7c88"))
	draw_rect(Rect2(-12, -8, 24, 2), Color("a9a9b6"))


func _draw_timber() -> void:
	_shadow()
	for i in 3:
		draw_rect(Rect2(-14, 2 - i * 7, 28, 6), Color("a87b4f") if i % 2 == 0 else Color("8e653d"))
		draw_circle(Vector2(-14, 5 - i * 7), 3.0, Color("d7b58a"))


func _draw_board() -> void:
	_shadow()
	draw_rect(Rect2(-10, -2, 3, 14), Color("6b4a2b"))
	draw_rect(Rect2(7, -2, 3, 14), Color("6b4a2b"))
	draw_rect(Rect2(-14, -18, 28, 18), Color("8e653d"))
	draw_rect(Rect2(-11, -15, 9, 6), Color("efe6d2"))
	draw_rect(Rect2(1, -15, 9, 4), Color("efe6d2"))
	draw_rect(Rect2(1, -9, 9, 6), Color("d9e7f0"))


func _draw_bin() -> void:
	_shadow()
	draw_rect(Rect2(-13, -8, 26, 18), Color("6b4a2b"))
	draw_rect(Rect2(-11, -6, 22, 5), Color("2a2622"))
	for i in 4:
		draw_circle(Vector2(-7 + i * 5, -4), 2.5, Color("3b3b40") if i % 2 == 0 else Color("b5652c"))
	draw_rect(Rect2(-13, 1, 26, 2), Color("4a321c"))


func _draw_door() -> void:
	_shadow()
	draw_rect(Rect2(-12, -20, 24, 32), Color("6b4a2b"))
	draw_rect(Rect2(-9, -17, 18, 29), Color("9a7146"))
	draw_circle(Vector2(5, -2), 1.8, Color("e8c45a"))


func _draw_ladder() -> void:
	draw_rect(Rect2(-9, -22, 3, 34), Color("8e653d"))
	draw_rect(Rect2(6, -22, 3, 34), Color("8e653d"))
	for i in 5:
		draw_rect(Rect2(-9, -18 + i * 7, 18, 2), Color("a87b4f"))
