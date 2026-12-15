extends Control
## Tactical HUD (UI pilot skin + combat UI pack 1.1, 1920x1080 layout):
## - top: initiative portraits (hover highlights the combatant and shows its numbers, click centres
##   the camera; never spends actions or ends turns) and a turn banner;
## - bottom centre: the shared hotbar (HudHotbar, owned by the HUD): when combat starts its Tools
##   tab closes and the Combat tab opens with every action, the action pips, Cancel and End Turn.
##   Item buttons, rearranging and rebindable keys live there;
## - bottom right: the combat log's own window (UiCombatLog: highlighted results, underlined
##   names); right: contextual End Combat.

const LOG_SIZE := UiCombatLog.WINDOW_SIZE

var feature: Node
var _portraits: HBoxContainer
var _banner: Label
var _end_combat: Button
var _log: UiCombatLog
var _inspect: CombatInspectPanel
var _top: Control
## The combatant last clicked in the initiative row (stays inspected until clicked again or the
## fight ends); hovering another portrait shows that one instead while the pointer is on it.
var pinned: Combatant
var _t := 0.0
## The log has been placed once this fight (HUD v05 dock: it starts collapsed when it has to rise
## above the dock, so it never covers the minimap at a large UI scale; the player can open it).
var _log_placed := false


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
	_top = top
	# The inspect panel (R1 art) under the initiative row, aimed at the inspected portrait.
	_inspect = CombatInspectPanel.new()
	add_child(_inspect)

	# Bottom right: the combat log's own window.
	_log = UiCombatLog.new()
	_log.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_log.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log.offset_left = -LOG_SIZE.x - UiTokens.COMBAT_LOG_MARGIN
	_log.offset_right = -UiTokens.COMBAT_LOG_MARGIN
	_log.offset_bottom = -UiTokens.COMBAT_LOG_MARGIN
	_log.set_collapsed(false)
	add_child(_log)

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
	_log.names = log_names()
	if feature != null and feature.encounter != null:
		_log.set_round(feature.encounter.round_number)
	_log.add_line(text)


## Name -> colour for the log: every combatant in the current fight (numbered names included).
func log_names() -> Dictionary:
	var out := {}
	if feature == null or feature.encounter == null:
		return out
	for c: Combatant in feature.encounter.combatants:
		out[c.display_name] = UiCombatLog.NAME_PARTY if c.team == Combatant.PARTY else UiCombatLog.NAME_HOSTILE
	return out


func log_text() -> String:
	return _log.log_text()


func log_window() -> UiCombatLog:
	return _log


func clear_log() -> void:
	_log.clear()
	_log_placed = false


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
	b.pressed.connect(func() -> void:
		feature.focus_combatant(c)
		pinned = null if pinned == c else c)
	b.name = "Portrait"
	cell.add_child(b)
	var fill := PortraitFill.new()
	fill.combatant = c
	b.add_child(fill)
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
		# Group Q: exact values only for the selected character; others get words, not numbers.
		var exact := is_selected_character(c)
		var health := "%d/%d" % [c.pool.get_hp(), c.pool.get_max_hp()] if exact else CombatInspectPanel.condition_text(c)
		p.tooltip_text = "%s%s\n%s" % [c.display_name, state_name, health]
		(cell.get_node("Info") as Label).text = "%s\n%s" % [c.display_name.replace("Kobold ", "").capitalize(), health]
	var mine: bool = feature.is_player_turn()
	_banner.text = ("Ambush turn: " if enc.ambush_round else "Round %d: " % enc.round_number) + \
		("your turn" if mine else ("%s's turn" % cur.display_name if cur else ""))
	_end_combat.visible = feature.can_end_combat()
	var hotbar := _hotbar()
	if hotbar != null:
		hotbar.set_message(feature.hint_text())
		_place_log(hotbar)
	_update_inspect()


## The party member the player controls: exact values are shown for them only (Group Q).
func is_selected_character(c: Combatant) -> bool:
	return c != null and feature != null and feature.encounter != null and c == feature.encounter.player()


## Who the inspect panel shows: the hovered portrait's combatant, else the pinned one.
func inspected() -> Combatant:
	var hl: Combatant = feature.highlighted if feature != null else null
	if hl != null:
		return hl
	if pinned != null and feature.encounter != null and feature.encounter.combatants.has(pinned):
		return pinned
	return null


func inspect_panel() -> CombatInspectPanel:
	return _inspect


func _update_inspect() -> void:
	var c := inspected()
	var level := 0
	if c != null:
		level = c.def.level if c.def else feature.hero.level
	_inspect.show_combatant(c, is_selected_character(c), level)
	if c == null:
		return
	var cell := _cell_for(c)
	var view := get_global_rect()
	var top := _top.get_global_rect()
	var anchor_x := view.get_center().x
	if cell != null:
		anchor_x = cell.get_global_rect().get_center().x
	var pos := Vector2(anchor_x - CombatInspectPanel.SIZE.x * 0.5, top.end.y + UiTokens.INSPECT_GAP)
	pos.x = clampf(pos.x, view.position.x + UiTokens.SPACE_L, view.end.x - CombatInspectPanel.SIZE.x - UiTokens.SPACE_L)
	_inspect.global_position = pos
	_inspect.pointer_x = anchor_x - view.position.x if cell != null else NAN
	_inspect.queue_redraw()


func _cell_for(c: Combatant) -> Control:
	for cell in _portraits.get_children():
		if cell.get_meta(&"combatant") == c:
			return cell
	return null


## Keeps the log window clear of the hotbar: it sits in the bottom-right corner when there is room
## beside the hotbar's frame (wide screens), else it rises to sit just above the frame's top edge,
## so it never covers Cancel or End Turn.
func _place_log(hotbar: HudHotbar) -> void:
	if hotbar.frame == null or not hotbar.frame.is_visible_in_tree():
		return
	var frame := hotbar.frame.get_global_rect()
	var view := get_global_rect()
	var margin := UiTokens.COMBAT_LOG_MARGIN
	var room := view.end.x - margin - frame.end.x - UiTokens.SPACE_M
	var bottom := -margin
	if room < LOG_SIZE.x:
		bottom = -(view.end.y - frame.position.y) - UiTokens.SPACE_S
		if not _log_placed:
			_log.set_collapsed(true)
	_log_placed = true
	if not is_equal_approx(_log.offset_bottom, bottom):
		_log.offset_bottom = bottom
		_log.set_collapsed(_log.is_collapsed())


## The hotbar the HUD owns (null before the world is set up).
func _hotbar() -> HudHotbar:
	if feature == null or feature.context == null or feature.context.hud == null:
		return null
	return feature.context.hud.hotbar


## Pip states [action 1, action 2, offensive] (the pips live on the hotbar now).
func pip_states() -> PackedStringArray:
	var h := _hotbar()
	return h.pip_states() if h != null else PackedStringArray(["empty", "empty", "empty"])


## Group Q's rising fill inside an initiative portrait: a translucent wash in the health colour
## (Shimmer purple while the Guard is active) rising from the bottom of the aperture to the
## combatant's remaining fraction. No numbers; the label under the portrait carries the words.
class PortraitFill extends Control:
	var combatant: Combatant
	var _shown := -1.0

	func _init() -> void:
		name = "Fill"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func fraction() -> float:
		if combatant == null:
			return 0.0
		var pool := combatant.pool
		if pool.get_shimmer_state() == ResourcePool.Shimmer.ACTIVE:
			return float(pool.get_shimmer()) / float(maxi(1, pool.get_max_shimmer()))
		return float(pool.get_hp()) / float(maxi(1, pool.get_max_hp()))

	func _process(_delta: float) -> void:
		var f := fraction()
		if not is_equal_approx(f, _shown):
			_shown = f
			queue_redraw()

	func _draw() -> void:
		if combatant == null:
			return
		var ap := UiInitiativePortrait.APERTURE
		var active := combatant.pool.get_shimmer_state() == ResourcePool.Shimmer.ACTIVE
		var c := UiTokens.SHIMMER if active else UiTokens.HEALTH
		var h := ap.size.y * clampf(_shown, 0.0, 1.0)
		draw_rect(Rect2(ap.position.x, ap.end.y - h, ap.size.x, h), Color(c, UiTokens.INITIATIVE_FILL_ALPHA))
