class_name CombatInspectPanel
extends Control
## The combat inspect panel on the approved R1 selected-character art (ASSET_CATALOGUE R1): the
## 600x480 panel shown at its 300x240 logical size (never stretched, so the header band and corner
## ornaments keep their shape), the independent header rails and fixed star under the name, and
## the upward pointer at the same half scale, drawn behind the panel so the panel hides the join.
##
## It shows the combatant under the hovered initiative portrait (or the one last clicked there):
## name and level, health (purple Shimmer HP while the Guard is active) and mana bars, a stats or
## condition line, and up to 14 status icons. Group Q rule: exact values only for the selected
## character (the party member you control, Rascal in this build). Anyone else shows the bars'
## fills with a plain-language condition ("Badly hurt") so nothing reads by colour alone.
## Presentation only; it reads Combatant state and never changes it.

const SIZE := UiTokens.INFO_PANEL_SIZE
const ART_SCALE := 0.5
const MAX_STATUS_ICONS := 14

var combatant: Combatant
## True when `combatant` is the selected character: exact values are shown.
var exact := false
## X (in this control's parent space) the pointer aims at; NAN hides the pointer.
var pointer_x := NAN

var _name: Label
var _hp: UiResourceBar
var _mp: UiResourceBar
var _hp_symbol: TextureRect
var _mp_row: Control
var _line: Label
var _status_strip: Control


func _init() -> void:
	name = "InspectPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size = SIZE
	size = SIZE
	var m := float(UiTokens.INFO_PANEL_MARGIN) * ART_SCALE
	_name = Label.new()
	_name.name = "Name"
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.clip_text = true
	_name.add_theme_font_override("font", UiTheme.display_font())
	_name.add_theme_font_size_override("font_size", UiTokens.INSPECT_NAME_SIZE)
	_name.add_theme_color_override("font_color", UiTokens.GOLD)
	_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_name.add_theme_constant_override("outline_size", 4)
	_name.position = Vector2(m, UiTokens.INSPECT_HEADER_TOP)
	_name.size = Vector2(SIZE.x - 2.0 * m, UiTokens.INSPECT_HEADER_HEIGHT)
	add_child(_name)

	var col := VBoxContainer.new()
	col.name = "Body"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	col.position = Vector2(m + UiTokens.SPACE_XS, UiTokens.INSPECT_BODY_TOP)
	col.size = Vector2(SIZE.x - 2.0 * (m + UiTokens.SPACE_XS), SIZE.y - UiTokens.INSPECT_BODY_TOP - m)
	add_child(col)
	var hp_row := _bar_row("icon_resource_health", &"health")
	_hp_symbol = hp_row.get_child(0) as TextureRect
	_hp = hp_row.get_child(1) as UiResourceBar
	col.add_child(hp_row)
	_mp_row = _bar_row("icon_resource_mana", &"mana")
	_mp = _mp_row.get_child(1) as UiResourceBar
	col.add_child(_mp_row)
	_line = Label.new()
	_line.name = "Line"
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = col.size.x
	_line.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	_line.add_theme_color_override("font_color", UiTokens.TEXT)
	col.add_child(_line)
	_status_strip = Control.new()
	_status_strip.name = "Statuses"
	_status_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_strip.custom_minimum_size = Vector2(col.size.x, UiTokens.INSPECT_STATUS_ICON * 2.0 + 2.0)
	_status_strip.draw.connect(_draw_statuses)
	col.add_child(_status_strip)
	visible = false


func _bar_row(symbol_id: String, kind: StringName) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	var sym := TextureRect.new()
	sym.texture = UiTheme.tex(symbol_id)
	sym.custom_minimum_size = Vector2(20, 20)
	sym.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sym.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sym.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sym)
	var bar := UiResourceBar.new()
	bar.kind = kind
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0, UiTokens.INSPECT_BAR_HEIGHT)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value_font_size = UiTokens.FONT_DENSE - 1
	row.add_child(bar)
	return row


## Shows `c` (null hides the panel). `p_exact`: show exact values (the selected character only).
func show_combatant(c: Combatant, p_exact: bool, level: int) -> void:
	combatant = c
	exact = p_exact
	visible = c != null
	if c == null:
		return
	_name.text = "%s  ·  Level %d" % [c.display_name, level]
	var pool := c.pool
	var shimmer_active := pool.get_shimmer_state() == ResourcePool.Shimmer.ACTIVE
	_hp.kind = &"shimmer" if shimmer_active else &"health"
	_hp_symbol.texture = UiTheme.tex("icon_resource_shimmer" if shimmer_active else "icon_resource_health")
	_hp.max_value = maxi(1, pool.get_max_shimmer() if shimmer_active else pool.get_max_hp())
	_hp.value = pool.get_shimmer() if shimmer_active else pool.get_hp()
	_mp_row.visible = pool.get_max_mp() > 0
	_mp.max_value = maxi(1, pool.get_max_mp())
	_mp.value = pool.get_mp()
	if exact:
		var hp_text := "%d/%d" % [int(_hp.value), int(_hp.max_value)]
		if pool.get_shimmer_state() == ResourcePool.Shimmer.DORMANT:
			hp_text += "  +%d" % pool.get_shimmer()
		_hp.value_text = hp_text
		_mp.value_text = "%d/%d" % [pool.get_mp(), pool.get_max_mp()]
		_line.text = "Armour %d · AP %d · Attack %+d\nAgility %d · Move %d tiles" % [c.armor, c.ap, c.attack_bonus,
				c.agility, c.move_tiles]
	else:
		_hp.value_text = condition_text(c)
		_mp.value_text = ""
		_line.text = state_text(c)
	_line.visible = _line.text != ""
	_status_strip.queue_redraw()
	queue_redraw()


## Plain-language health for a combatant whose exact values are hidden.
static func condition_text(c: Combatant) -> String:
	var pool := c.pool
	if pool.get_shimmer_state() == ResourcePool.Shimmer.ACTIVE:
		return "Shimmer Guard"
	var f := float(pool.get_hp()) / float(maxi(1, pool.get_max_hp()))
	if f >= 0.999:
		return "Unhurt"
	if f >= 0.66:
		return "Lightly hurt"
	if f >= 0.33:
		return "Hurt"
	if f > 0.0:
		return "Badly hurt"
	return "Down"


## A non-active state in words ("" while active).
static func state_text(c: Combatant) -> String:
	if c.state == Combatant.State.ACTIVE:
		return ""
	return String(Combatant.State.keys()[c.state]).capitalize()


func _draw() -> void:
	var panel := UiTheme.tex(UiTokens.INFO_PANEL)
	var pointer := UiTheme.tex(UiTokens.INFO_POINTER_UP)
	# Pointer first, so the panel covers the join (R1 assembly rule).
	if pointer != null and not is_nan(pointer_x):
		var ps := pointer.get_size() * ART_SCALE
		var px := clampf(pointer_x - position.x, 24.0 + ps.x * 0.5, SIZE.x - 24.0 - ps.x * 0.5)
		draw_texture_rect(pointer, Rect2(Vector2(px - ps.x * 0.5, UiTokens.INSPECT_POINTER_TOP), ps), false)
	if panel != null:
		draw_texture_rect(panel, Rect2(Vector2.ZERO, SIZE), false)
	else:
		draw_style_box(UiTheme.placeholder_box(UiTokens.INDIGO), Rect2(Vector2.ZERO, SIZE))
	_draw_header_rule()


## The header divider: two rails stretched horizontally only, the star at its own size between.
func _draw_header_rule() -> void:
	var left := UiTheme.tex(UiTokens.INFO_HEADER_LEFT)
	var right := UiTheme.tex(UiTokens.INFO_HEADER_RIGHT)
	var star := UiTheme.tex(UiTokens.INFO_HEADER_STAR)
	var y := UiTokens.INSPECT_RULE_Y
	var m := float(UiTokens.INFO_PANEL_MARGIN) * ART_SCALE
	var cx := SIZE.x * 0.5
	var star_size := star.get_size() * ART_SCALE if star != null else Vector2(20, 20)
	var gap := star_size.x * 0.5 + 2.0
	if left != null:
		var h := left.get_size().y * ART_SCALE
		draw_texture_rect(left, Rect2(m, y - h * 0.5, cx - gap - m, h), false)
	if right != null:
		var h := right.get_size().y * ART_SCALE
		draw_texture_rect(right, Rect2(cx + gap, y - h * 0.5, SIZE.x - m - cx - gap, h), false)
	if star != null:
		draw_texture_rect(star, Rect2(Vector2(cx, y) - star_size * 0.5, star_size), false)


func _draw_statuses() -> void:
	if combatant == null:
		return
	var shown := combatant.statuses.entries().filter(func(e: Dictionary) -> bool: return e.buildup > 0)
	var s := UiTokens.INSPECT_STATUS_ICON
	var per_row := maxi(1, int((_status_strip.size.x + 2.0) / (s + 2.0)))
	for i in mini(shown.size(), MAX_STATUS_ICONS):
		var at := Vector2((i % per_row) * (s + 2.0), (i / per_row) * (s + 2.0))
		UiStatusOverlay.draw_icon(_status_strip, Rect2(at, Vector2(s, s)), shown[i])
