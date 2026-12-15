extends Control
## Tactical HUD (UI pilot skin + combat UI pack 1.1, 1920x1080 layout):
## - top: initiative portraits (hover highlights the combatant and shows its numbers, click centres
##   the camera; never spends actions or ends turns) and a turn banner;
## - bottom centre: the shared hotbar (HudHotbar, owned by the HUD): when combat starts its Tools
##   tab closes and the Combat tab opens with every action, the action pips, Cancel and End Turn.
##   Item buttons, rearranging and rebindable keys live there;
## - bottom right: the dice / modifier / damage log; right: contextual End Combat.

const LOG_SIZE := Vector2(380, 250)

var feature: Node
var _portraits: HBoxContainer
var _banner: Label
var _end_combat: Button
var _log: RichTextLabel
var _inspect: Label
var _log_lines: PackedStringArray = []
var _t := 0.0


func _init() -> void:
	name = "CombatHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.position.y = 12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	add_child(top)
	_portraits = HBoxContainer.new()
	_portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	_portraits.add_theme_constant_override("separation", 6)
	top.add_child(_portraits)
	_banner = _label("", 26, UiTokens.GOLD)
	_banner.add_theme_font_override("font", UiTheme.heading_font())
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_banner)
	_inspect = _label("", 18, UiTokens.TEXT)
	_inspect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_inspect)

	# Bottom right: the combat log window.
	var log_panel := UiFrame.new(true)
	log_panel.name = "CombatLog"
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_panel.offset_left = -LOG_SIZE.x - 18
	log_panel.offset_top = -LOG_SIZE.y - 18
	log_panel.offset_right = -18
	log_panel.offset_bottom = -18
	log_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(log_panel)
	var log_col := VBoxContainer.new()
	log_col.add_theme_constant_override("separation", 4)
	log_panel.add_child(log_col)
	var log_title := Label.new()
	log_title.text = "Combat log"
	log_title.theme_type_variation = &"SectionLabel"
	log_col.add_child(log_title)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", UiTokens.FONT_DENSE)
	_log.add_theme_color_override("default_color", UiTokens.TEXT)
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	log_col.add_child(_log)

	_end_combat = Button.new()
	_end_combat.text = "End Combat"
	_end_combat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_end_combat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_end_combat.position.x -= 28
	_end_combat.custom_minimum_size = Vector2(190, 56)
	_end_combat.focus_mode = Control.FOCUS_NONE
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
	# Dice rolls get the small d20 mark; the numbers stay live text.
	var d20 := UiTheme.tex("icon_log_d20")
	if d20 != null and text.contains("d20"):
		_log.add_image(d20, 18, 18)
		_log.add_text(" ")
	_log.add_text(text + "\n")


func log_text() -> String:
	return "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.clear()


func rebuild_portraits() -> void:
	for c in _portraits.get_children():
		_portraits.remove_child(c)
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


## Portrait asset id for a combatant (EnemyDef.portrait; Rascal's own id for the hero).
static func portrait_id_for(c: Combatant) -> String:
	if c.is_player:
		return "portrait_rascal"
	if c.def != null and c.def.portrait != &"":
		return String(c.def.portrait)
	return ""


## One initiative entry: the layered portrait, with the live name and HP under it.
func _portrait(c: Combatant) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.custom_minimum_size.x = 96
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.set_meta(&"combatant", c)
	var b := UiInitiativePortrait.new()
	b.focus_mode = Control.FOCUS_NONE
	b.portrait_id = portrait_id_for(c)
	b.party = c.team == Combatant.PARTY
	b.mouse_entered.connect(func() -> void: feature.highlight_combatant(c))
	b.mouse_exited.connect(func() -> void: feature.highlight_combatant(null))
	b.pressed.connect(func() -> void: feature.focus_combatant(c))
	b.name = "Portrait"
	cell.add_child(b)
	var l := _label("", UiTokens.FONT_DENSE - 2, UiTokens.TEXT)
	l.name = "Info"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(l)
	return cell


func _process(delta: float) -> void:
	_t += delta
	if not visible or feature == null or feature.encounter == null:
		return
	var enc: Encounter = feature.encounter
	var cur := enc.current()
	for cell in _portraits.get_children():
		var c: Combatant = cell.get_meta(&"combatant")
		var p: UiInitiativePortrait = cell.get_node("Portrait")
		p.current = c == cur
		p.badge_state = c.state if c.state != Combatant.State.ACTIVE else -1
		var state_name := "" if c.state == Combatant.State.ACTIVE else \
				" (%s)" % String(Combatant.State.keys()[c.state]).capitalize()
		p.tooltip_text = "%s%s" % [c.display_name, state_name]
		(cell.get_node("Info") as Label).text = "%s\n%d/%d" % [c.display_name.replace("Kobold ", "").capitalize(),
				c.pool.get_hp(), c.pool.get_max_hp()]
	var mine: bool = feature.is_player_turn()
	_banner.text = ("Ambush turn: " if enc.ambush_round else "Round %d: " % enc.round_number) + \
		("your turn" if mine else ("%s's turn" % cur.display_name if cur else ""))
	_end_combat.visible = feature.can_end_combat()
	var hotbar := _hotbar()
	if hotbar != null:
		hotbar.set_message(feature.hint_text())
	var hl: Combatant = feature.highlighted
	_inspect.text = "" if hl == null else "%s  L%d  HP %d/%d  AR %d  AP %d  Attack %+d  Agility %d  Move %d%s" % [
		hl.display_name, hl.def.level if hl.def else feature.hero.level, hl.pool.get_hp(), hl.pool.get_max_hp(),
		hl.armor, hl.ap, hl.attack_bonus, hl.agility, hl.move_tiles,
		("  XP %d" % hl.xp) if hl.xp > 0 else ""]


## The hotbar the HUD owns (null before the world is set up).
func _hotbar() -> HudHotbar:
	if feature == null or feature.context == null or feature.context.hud == null:
		return null
	return feature.context.hud.hotbar


## Pip states [action 1, action 2, offensive] (the pips live on the hotbar now).
func pip_states() -> PackedStringArray:
	var h := _hotbar()
	return h.pip_states() if h != null else PackedStringArray(["empty", "empty", "empty"])
