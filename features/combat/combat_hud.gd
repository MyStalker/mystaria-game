extends Control
## Functional placeholder tactical HUD (native controls, no baked artwork):
## - top: initiative portraits (hover highlights the combatant and shows its numbers, click centres
##   the camera; never spends actions or ends turns) and a turn banner;
## - bottom: two action pips plus a separate offensive-attack marker; hovering or selecting an action
##   makes the pips it would cost sparkle (preview only, nothing is spent);
## - action bar: every available action, two-action commands marked "◆◆"; End Turn (also Space);
## - bottom left: dice / modifier / damage log; right: contextual End Combat.
##
## Extension hooks: ACTION_BAR (order, labels, tabs) and `keybinds` are data so later milestones can
## add tabs, positions and rebinding without rewriting this file.

## [action id, label, tab]. Costs come from Encounter.ACTION_COSTS.
const ACTION_BAR := [
	[&"quick_attack", "Quick Attack", &"attack"],
	[&"full_attack", "Full Attack", &"attack"],
	[&"dash", "Dash", &"move"],
	[&"double_dash", "Double Dash", &"move"],
	[&"half_parry", "Half Parry", &"defend"],
	[&"full_parry", "Full Parry", &"defend"],
	[&"interact", "Support", &"other"],
	[&"capture", "Capture", &"other"],
]
## Default capture cost shown on the button: the rope comes out of the ordinary pack (1) + tie (1).
const CAPTURE_DEFAULT_COST := 2
## Provisional keybinds (exact bindings are under review): action id -> label shown on the button.
var keybinds := { &"end_turn": "Space", &"cancel": "Esc / Right click" }

var feature: Node
var _portraits: HBoxContainer
var _banner: Label
var _hint: Label
var _pips: Control
var _bar: HBoxContainer
var _buttons := {}
var _end_turn: Button
var _end_combat: Button
var _log: RichTextLabel
var _inspect: Label
var _log_lines: PackedStringArray = []
var preview_cost := 0
var _hover_cost := 0
var _t := 0.0


func _init() -> void:
	name = "CombatHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.position.y = 8
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(top)
	_portraits = HBoxContainer.new()
	_portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	_portraits.add_theme_constant_override("separation", 4)
	top.add_child(_portraits)
	_banner = _label("", 16, Color("ffe7a6"))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_banner)
	_inspect = _label("", 12, Color(0.9, 0.9, 1.0))
	_inspect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_inspect)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 10
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)
	_hint = _label("", 13, Color("ffd27a"))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_hint)
	_pips = Control.new()
	_pips.custom_minimum_size = Vector2(120, 26)
	_pips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	bottom.add_child(_pips)
	_bar = HBoxContainer.new()
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("separation", 4)
	bottom.add_child(_bar)
	for a in ACTION_BAR:
		var cost: int = CAPTURE_DEFAULT_COST if a[0] == &"capture" else Encounter.ACTION_COSTS[a[0]]
		var b := Button.new()
		b.text = a[1] + ("  ◆◆" if cost == 2 else "  ◆")
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_on_action.bind(a[0]))
		b.mouse_entered.connect(func() -> void: _hover_cost = cost)
		b.mouse_exited.connect(func() -> void: _hover_cost = 0)
		_bar.add_child(b)
		_buttons[a[0]] = b
	_end_turn = Button.new()
	_end_turn.text = "End Turn (%s)" % keybinds[&"end_turn"]
	_end_turn.focus_mode = Control.FOCUS_NONE
	_end_turn.add_theme_font_size_override("font_size", 13)
	_end_turn.pressed.connect(func() -> void: feature.end_turn_pressed())
	_bar.add_child(_end_turn)

	var log_panel := PanelContainer.new()
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_panel.position += Vector2(10, -60)
	log_panel.custom_minimum_size = Vector2(400, 140)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.05, 0.08, 0.78)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(6)
	log_panel.add_theme_stylebox_override("panel", bg)
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_panel)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 11)
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	log_panel.add_child(_log)

	_end_combat = Button.new()
	_end_combat.text = "End Combat"
	_end_combat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_end_combat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_end_combat.position.x -= 16
	_end_combat.focus_mode = Control.FOCUS_NONE
	_end_combat.add_theme_font_size_override("font_size", 16)
	_end_combat.visible = false
	_end_combat.pressed.connect(func() -> void: feature.end_combat_pressed())
	add_child(_end_combat)


func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func add_log(text: String) -> void:
	_log_lines.append(text)
	_log.append_text(text + "\n")


func log_text() -> String:
	return "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.clear()


func rebuild_portraits() -> void:
	for c in _portraits.get_children():
		c.queue_free()
	var enc: Encounter = feature.encounter
	if enc == null:
		return
	for c in enc.order:
		_portraits.add_child(_portrait(c))
	# Joined combatants waiting for the next round.
	for c in enc.combatants:
		if not enc.order.has(c) and c.state != Combatant.State.DEAD:
			var p := _portrait(c)
			p.modulate.a = 0.55
			_portraits.add_child(p)


func _portrait(c: Combatant) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(74, 40)
	b.add_theme_font_size_override("font_size", 11)
	b.set_meta(&"combatant", c)
	b.mouse_entered.connect(func() -> void: feature.highlight_combatant(c))
	b.mouse_exited.connect(func() -> void: feature.highlight_combatant(null))
	b.pressed.connect(func() -> void: feature.focus_combatant(c))
	var sb := StyleBoxFlat.new()
	sb.bg_color = (Color("3a5a8a") if c.team == Combatant.PARTY else Color("7a3a34")).darkened(0.2)
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(2)
	sb.border_color = Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", sb)
	return b


func _process(delta: float) -> void:
	_t += delta
	if not visible or feature == null or feature.encounter == null:
		return
	var enc: Encounter = feature.encounter
	var cur := enc.current()
	for b in _portraits.get_children():
		var c: Combatant = b.get_meta(&"combatant")
		var status := ""
		match c.state:
			Combatant.State.INCAPACITATED: status = " ↓"
			Combatant.State.DEAD: status = " ✕"
			Combatant.State.KNOCKED_OUT: status = " KO"
			Combatant.State.CAPTURED: status = " ⛓"
		b.text = "%s%s\n%d/%d" % [c.display_name.replace("Kobold ", ""), status, c.pool.get_hp(), c.pool.get_max_hp()]
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal")
		sb.border_color = Color(1, 0.85, 0.3) if c == cur else Color(0, 0, 0, 0)
	var mine: bool = feature.is_player_turn()
	_banner.text = ("Ambush turn: " if enc.ambush_round else "Round %d: " % enc.round_number) + \
		("your turn" if mine else ("%s's turn" % cur.display_name if cur else ""))
	for id in _buttons:
		var b: Button = _buttons[id]
		var st: Dictionary = feature.action_state(id)
		b.disabled = not mine or not st.ok
		b.tooltip_text = st.reason
		b.set_pressed_no_signal(feature.selected_action == id)
	_end_turn.disabled = not mine or feature.is_busy()
	_end_combat.visible = feature.can_end_combat()
	_hint.text = feature.hint_text()
	var hl: Combatant = feature.highlighted
	_inspect.text = "" if hl == null else "%s  L%d  HP %d/%d  AR %d  AP %d  Attack %+d  Agility %d  Move %d%s" % [
		hl.display_name, hl.def.level if hl.def else feature.hero.level, hl.pool.get_hp(), hl.pool.get_max_hp(),
		hl.armor, hl.ap, hl.attack_bonus, hl.agility, hl.move_tiles,
		("  XP %d" % hl.xp) if hl.xp > 0 else ""]
	preview_cost = _hover_cost if _hover_cost > 0 else (feature.action_cost(feature.selected_action) if feature.selected_action != &"" else 0)
	_pips.queue_redraw()


func _draw_pips() -> void:
	if feature == null or feature.encounter == null:
		return
	var p: Combatant = feature.encounter.player()
	if p == null:
		return
	var mine: bool = feature.is_player_turn()
	var left := p.actions_left if mine else 0
	var spend := mini(preview_cost, left) if mine else 0
	for i in 2:
		var centre := Vector2(26 + i * 28, 13)
		var avail := i < left
		var sparkle := avail and i >= left - spend
		var col := Color("ffcf5a") if avail else Color(0.3, 0.3, 0.3)
		if sparkle:
			var k := 0.5 + 0.5 * sin(_t * 10.0)
			col = col.lerp(Color.WHITE, k)
			_pips.draw_circle(centre, 12 + 2 * k, Color(1, 1, 1, 0.25))
		_pips.draw_circle(centre, 9, col)
		_pips.draw_arc(centre, 9, 0, TAU, 20, Color.BLACK, 1.5)
	# Separate offensive-attack marker (diamond).
	var dc := Vector2(98, 13)
	var off_avail := mine and not p.offensive_used
	var pts := PackedVector2Array([dc + Vector2(0, -10), dc + Vector2(10, 0), dc + Vector2(0, 10), dc + Vector2(-10, 0)])
	var oc := Color("ff6a5a") if off_avail else Color(0.3, 0.3, 0.3)
	if off_avail and feature.selected_action in Encounter.OFFENSIVE:
		oc = oc.lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 10.0))
	_pips.draw_colored_polygon(pts, oc)


func _on_action(id: StringName) -> void:
	feature.select_action(id)
