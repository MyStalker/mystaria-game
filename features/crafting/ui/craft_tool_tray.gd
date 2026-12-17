class_name CraftToolTray
extends Control
## The tool strip a minigame shows when its tools wear: for each tool role, the copy in hand
## with its durability, and every other copy Rascal has (spares, worn copies, broken copies).
## Click a copy to take it in hand; click a role's name to make it the active tool (minigames
## with several hand tools, like carving, listen to `role_selected`).
##
##     var tray := CraftToolTray.new()
##     add_child(tray)
##     tray.bind(self, [&"carving_saw", &"carving_chisel", &"file"])
##     tray.position = Vector2(size.x - tray.size.x - 16, 16)
##
## Look: Morrie's painted tray backing (09 workshop UI) behind drawn rows, wear bars and chips
## (all live state), sized for the 1080p base. Reads everything from the
## minigame's context, so it is always in step with CraftToolWear.

signal role_selected(role: StringName)

const ROW_H := 58.0
const CHIP := 22.0
const CHIP_GAP := 5.0
const WIDTH := 300.0
const PAD := 10.0

var game: CraftMinigame
var roles: Array[StringName] = []
## The role highlighted as the active tool (set by the minigame).
var active_role: StringName = &""
## Rects of clickable things, rebuilt every draw: [{rect, role, copy (Dictionary or null)}].
var _hits: Array[Dictionary] = []
var _flash := {}


func bind(p_game: CraftMinigame, p_roles: Array[StringName]) -> void:
	game = p_game
	roles = p_roles
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WIDTH, PAD * 2.0 + ROW_H * roles.size() + 20.0)
	size = custom_minimum_size
	if not game.tool_broken.is_connected(_on_broken):
		game.tool_broken.connect(_on_broken)
		game.tool_swapped.connect(func(_r: StringName) -> void: queue_redraw())
	queue_redraw()


func _process(_delta: float) -> void:
	if game != null and game.running:
		queue_redraw()


func _on_broken(role: StringName) -> void:
	_flash[role] = 1.0
	queue_redraw()


## Copies for a role, as the context lists them.
func copies(role: StringName) -> Array[Dictionary]:
	if game == null or game.context == null:
		return []
	return game.context.tool_copies(role)


## Clicks a copy (also used by scripted players). Returns true if it was taken in hand.
func pick(role: StringName, copy: Dictionary) -> bool:
	if copy.get("broken", false):
		return false
	return game.swap_tool(role, copy.item_id, copy.grade, copy.index)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for h in _hits:
		if (h.rect as Rect2).has_point(event.position):
			if h.copy == null:
				active_role = h.role
				role_selected.emit(h.role)
			else:
				pick(h.role, h.copy)
			accept_event()
			queue_redraw()
			return


func _draw() -> void:
	_hits.clear()
	if game == null or game.context == null:
		return
	var font := get_theme_default_font()
	# Morrie's unlettered tray backing (09 workshop UI), nine-sliced at the width's scale so its
	# frame keeps its painted size; the drawn panel without it.
	var src := CraftSharedArt.tex("crafting_tool_tray")
	var skin := CraftSharedArt.nine_scaled("crafting_tool_tray", WIDTH / src.get_width(), 44.0) if src != null else null
	if skin != null:
		draw_style_box(skin, Rect2(Vector2.ZERO, size))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.095, 0.12, 0.92))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.47, 0.32, 0.9), false, 2.0)
	draw_string(font, Vector2(PAD, PAD + 12.0), "Tools", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.92, 0.88, 0.78))
	var y := PAD + 20.0
	for role in roles:
		var row := Rect2(PAD, y, WIDTH - PAD * 2.0, ROW_H - 6.0)
		var active := role == active_role
		draw_rect(row, Color(0.22, 0.19, 0.13, 0.95) if active else Color(0.15, 0.14, 0.17, 0.95))
		if _flash.get(role, 0.0) > 0.0:
			draw_rect(row, Color(0.9, 0.25, 0.2, 0.35 * _flash[role]))
			_flash[role] = maxf(0.0, _flash[role] - 0.03)
		_hits.append({"rect": Rect2(row.position, Vector2(row.size.x, 18.0)), "role": role, "copy": null})
		var imp := game.context.implement(role)
		var cond := game.context.tool_condition(role)
		var broken := game.context.tool_broken(role)
		var name := imp.describe() if not imp.missing else "No %s" % String(role).replace("_", " ")
		if broken:
			name += "  BROKEN"
		draw_string(font, row.position + Vector2(6, 14), name, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 12.0, 13,
				Color(1.0, 0.55, 0.45) if broken else Color(0.95, 0.93, 0.88))
		# Durability bar of the copy in hand.
		var bar := Rect2(row.position + Vector2(6, 20), Vector2(row.size.x - 12.0, 6))
		draw_rect(bar, Color(0.05, 0.05, 0.06))
		if cond.max > 0.0:
			var share := clampf(cond.durability / cond.max, 0.0, 1.0)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), _wear_colour(share))
		else:
			draw_rect(bar, Color(0.4, 0.4, 0.45, 0.5))
		# Every copy: click to take it in hand.
		var x := row.position.x + 6.0
		var cy := row.position.y + 30.0
		for c in copies(role):
			var r := Rect2(x, cy, CHIP, CHIP)
			var share: float = clampf(c.durability / c.max, 0.0, 1.0) if c.max > 0.0 else 1.0
			draw_rect(r, Color(0.07, 0.07, 0.08))
			if c.broken:
				draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), Color(0.9, 0.3, 0.25), 2.0)
				draw_line(Vector2(r.end.x - 4, r.position.y + 4), Vector2(r.position.x + 4, r.end.y - 4), Color(0.9, 0.3, 0.25), 2.0)
			else:
				var fill := Rect2(r.position + Vector2(3, r.size.y - 3 - (r.size.y - 6) * share), Vector2(r.size.x - 6, (r.size.y - 6) * share))
				draw_rect(fill, _wear_colour(share))
			var mat_col := Color(0.62, 0.48, 0.95) if c.material == &"adamantite" else Color(0.72, 0.74, 0.8)
			draw_rect(r, Color(1.0, 0.85, 0.35) if c.get("equipped", false) else mat_col, false, 2.0 if c.get("equipped", false) else 1.0)
			_hits.append({"rect": r, "role": role, "copy": c})
			x += CHIP + CHIP_GAP
			if x + CHIP > row.end.x:
				break
		y += ROW_H


static func _wear_colour(share: float) -> Color:
	if share > 0.5:
		return Color(0.45, 0.78, 0.42)
	if share > 0.2:
		return Color(0.92, 0.75, 0.3)
	return Color(0.9, 0.35, 0.25)
