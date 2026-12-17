class_name CarvingToolBar
extends HBoxContainer
## R4 (Stalker, December 15): the carving tools as a bar of buttons under the bench. Each button
## carries the tool's name, an icon and its number hotkey (1, 2, 3, the same keys that pick it),
## how many working copies are at hand (one a slot, counted across slots) and the wear of
## the copy in hand. Clicking a button, like its number key, makes it the tool in hand; if that
## copy is broken a working spare is taken at once (CarvingMinigame.choose_tool).
##
## Placeholder look: the project's action-slot art (assets/ui/hotbar/ui_action_slot_*) holds the
## icon, and the icons are simple shapes drawn in code until Morrie paints bespoke buttons and
## icons (CarvingConfig.tool_icons is the hook for the icons).

const HEIGHT := 76.0
const BUTTON_W := 228.0
const GAP := 12

var game: CarvingMinigame
var buttons: Array[CarvingToolButton] = []


func bind(p_game: CarvingMinigame) -> void:
	game = p_game
	add_theme_constant_override("separation", GAP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in buttons:
		b.queue_free()
	buttons.clear()
	for r in CarvingMinigame.ROLES:
		var b := CarvingToolButton.new()
		b.game = game
		b.role = r
		b.name = "Tool_%s" % String(r)
		b.custom_minimum_size = Vector2(BUTTON_W, HEIGHT)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(game.choose_tool.bind(r))
		add_child(b)
		buttons.append(b)


## The button for `role` (tests and captures).
func button_for(role: StringName) -> CarvingToolButton:
	for b in buttons:
		if b.role == role:
			return b
	return null


func _process(_delta: float) -> void:
	if game != null and game.running and visible:
		for b in buttons:
			b.queue_redraw()


## One tool button: slot art with the icon, the hotkey badge, the name, the copies at hand and the
## wear bar of the copy in hand.
class CarvingToolButton extends BaseButton:
	const SLOT := Vector2(64, 64)
	const ICON := Vector2(46, 46)

	var game: CarvingMinigame
	var role: StringName = &""

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _ready() -> void:
		tooltip_text = tooltip()

	## Hotkey, name and what the tool does (also the button's tooltip).
	func tooltip() -> String:
		if game == null:
			return ""
		var what := {CarvingMinigame.SAW: "Big pieces along a straight line.", CarvingMinigame.CHISEL: "Quick chips, struck with the hammer.",
			CarvingMinigame.FILE: "Thin layers for the finish."}
		return "%d  %s\n%s\nPress %d or click to take it in hand. Q / E turn it." % [CarvingMinigame.tool_hotkey(role),
			game.tool_label(role), what.get(role, ""), CarvingMinigame.tool_hotkey(role)]

	func is_active() -> bool:
		return game != null and game.role == role

	## Slot state for the art: selected when it is the tool in hand.
	func visual_state() -> StringName:
		if game == null or not game.tool_available(role):
			return &"disabled"
		if is_active():
			return &"selected"
		if is_pressed():
			return &"pressed"
		if is_hovered():
			return &"hover"
		return &"normal"

	## "4 at hand", or what is wrong.
	func copies_text() -> String:
		if game == null:
			return ""
		var n := game.working_copies(role)
		if n <= 0:
			return "All broken"
		if not game.tool_ready(role):
			return "Broken: %d spare%s" % [n, "" if n == 1 else "s"]
		return "%d at hand" % n

	func _draw() -> void:
		if game == null or game.context == null:
			return
		var st := visual_state()
		var font := MinigameArt.font()
		var active := is_active()
		# The plate behind the whole button (placeholder until Morrie's bespoke buttons).
		var plate := Rect2(Vector2.ZERO, size)
		var backing := CarvingArt.tex("button_selected" if active else ("button_hover" if st == &"hover" else ("button_disabled" if st == &"disabled" else "button_normal")))
		if backing != null:
			# Morrie's painted backing (candidate): the four states share one size.
			draw_texture_rect(backing, plate, false)
		else:
			draw_rect(plate, Color(0.10, 0.095, 0.12, 0.9))
			var edge := UiTokens.GOLD if active else (Color(0.55, 0.47, 0.32, 0.9) if st == &"hover" else Color(0.32, 0.29, 0.3, 0.9))
			draw_rect(plate, edge, false, 2.0 if active else 1.0)
		# Slot art with the icon.
		var slot_rect := Rect2(Vector2(6, (size.y - SLOT.y) * 0.5), SLOT)
		var slot := UiTheme.tex("ui_action_slot_" + String(st))
		if slot != null:
			draw_texture_rect(slot, slot_rect, false)
		else:
			draw_rect(slot_rect.grow(-4), Color(UiTokens.INDIGO, 0.9))
		var tint := Color(0.62, 0.62, 0.66, 0.6) if st == &"disabled" else Color.WHITE
		var icon_rect := Rect2(slot_rect.get_center() - ICON * 0.5, ICON)
		var art: Texture2D = game.cfg.tool_icons.get(role, null)
		if art == null:
			art = CarvingArt.icon(role)
		if art != null:
			draw_texture_rect(art, icon_rect, false, tint)
		else:
			CarvingToolBar.draw_placeholder_icon(self, role, icon_rect, tint)
		if not game.tool_ready(role):
			var r := icon_rect.grow(-6)
			draw_line(r.position, r.end, Color(0.95, 0.3, 0.25), 3.0)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Color(0.95, 0.3, 0.25), 3.0)
		# Hotkey badge on the slot's corner.
		var badge := Rect2(slot_rect.position + Vector2(-2, -2), Vector2(22, 22))
		var cap := CarvingArt.tex("keycap")
		if cap != null:
			draw_texture_rect(cap, badge.grow(1.0), false)
			draw_rect(badge.grow(-3.0), Color(0.05, 0.05, 0.07, 0.75))
			if active:
				draw_rect(badge.grow(1.0), UiTokens.GOLD, false, 1.0)
		else:
			draw_rect(badge, Color(0.05, 0.05, 0.07, 0.95))
			draw_rect(badge, UiTokens.GOLD if active else Color(0.75, 0.72, 0.66), false, 1.5)
		draw_string(font, badge.position + Vector2(0, 17), str(CarvingMinigame.tool_hotkey(role)), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 16,
			UiTokens.GOLD if active else CraftUi.TEXT)
		# Name, copies at hand, wear of the copy in hand.
		var x := slot_rect.end.x + 10.0
		var w := size.x - x - 10.0
		draw_string(font, Vector2(x, 26), game.tool_label(role), HORIZONTAL_ALIGNMENT_LEFT, w, 20, UiTokens.GOLD if active else CraftUi.TEXT)
		var ready := game.tool_ready(role)
		draw_string(font, Vector2(x, 46), copies_text(), HORIZONTAL_ALIGNMENT_LEFT, w, 14, CraftUi.MUTED if ready else CraftUi.WARN)
		var bar := Rect2(x, 56, w, 7)
		draw_rect(bar, Color(0.05, 0.05, 0.06))
		var cond := game.context.tool_condition(role)
		if cond.max > 0.0:
			var share := clampf(cond.durability / cond.max, 0.0, 1.0)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), CraftToolTray._wear_colour(share))
		else:
			draw_rect(bar, Color(0.4, 0.4, 0.45, 0.5))
		var frame := CarvingArt.tex("wear_frame")
		if frame != null:
			draw_texture_rect_region(frame, bar.grow(2.0), CarvingArt.WEAR_FRAME_REGION)


## Placeholder icons, drawn in code until Morrie's: a saw, a chisel and a file, each lying
## diagonally across `r` with its handle at the bottom left.
static func draw_placeholder_icon(ci: CanvasItem, role: StringName, r: Rect2, tint: Color) -> void:
	var steel := Color(0.78, 0.8, 0.86) * tint
	var steel_dark := Color(0.4, 0.42, 0.48) * tint
	var wood := Color(0.62, 0.42, 0.24) * tint
	var a := r.position + Vector2(r.size.x * 0.12, r.size.y * 0.88)
	var b := r.position + Vector2(r.size.x * 0.9, r.size.y * 0.1)
	var d := (b - a).normalized()
	var n := d.orthogonal()
	var u := r.size.x / 46.0
	var handle_end := a + d * 14.0 * u
	ci.draw_line(a, handle_end, wood, 7.0 * u)
	match role:
		CarvingMinigame.SAW:
			# A tapering blade with teeth along one edge.
			var tipp := b
			var blade := PackedVector2Array([handle_end + n * 5.0 * u, tipp + n * 1.5 * u, tipp - n * 1.0 * u, handle_end - n * 3.0 * u])
			ci.draw_colored_polygon(blade, steel)
			var k := 0.0
			var length := handle_end.distance_to(tipp)
			while k < length - 3.0 * u:
				var t := k / length
				var w := lerpf(3.0, 1.0, t) * u
				var p := handle_end + d * k - n * w
				ci.draw_line(p, p + d * 2.0 * u - n * 2.5 * u, steel_dark, 1.5 * u)
				k += 4.0 * u
		CarvingMinigame.CHISEL:
			# A long shank ending in a bevelled edge.
			var edge := b - d * 2.0 * u
			ci.draw_line(handle_end, edge, steel, 5.0 * u)
			ci.draw_colored_polygon(PackedVector2Array([edge + n * 4.0 * u, edge - n * 4.0 * u, b + n * 0.5 * u]), steel)
			ci.draw_line(edge + n * 4.0 * u, edge - n * 4.0 * u, Color(1, 1, 1, 0.9) * tint, 1.5 * u)
			# Ferrule.
			ci.draw_line(handle_end - d * 2.0 * u, handle_end + d * 1.0 * u, steel_dark, 8.0 * u)
		CarvingMinigame.FILE:
			# A flat bar with cross-cut teeth.
			var p0 := handle_end + d * 2.0 * u
			var hw := 4.0 * u
			ci.draw_colored_polygon(PackedVector2Array([p0 + n * hw, b + n * hw * 0.7, b - n * hw * 0.7, p0 - n * hw]), steel)
			var k := 3.0 * u
			var length := p0.distance_to(b)
			while k < length - 2.0 * u:
				var p := p0 + d * k
				ci.draw_line(p + n * hw * 0.8, p + d * 2.5 * u - n * hw * 0.8, steel_dark, 1.2 * u)
				k += 3.0 * u
		_:
			ci.draw_line(handle_end, b, steel, 4.0 * u)
