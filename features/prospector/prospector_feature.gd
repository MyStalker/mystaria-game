extends Node
## Prospector feature. While the prospector is the selected tool, clicking (primary action) scans:
## a mouse-aimed cone underground, or a radius around Rascal on the surface. Results go out on
## Events.prospect_reading (audio listens there), to a world-space pulse (ProspectorView) and to
## a HUD line, and a symbol over Rascal's head for each ore type picked up (ProspectorSymbols).
## Also hosts the F5 hidden-ore debug overlay.
##
## Scan settings come from the prospector's ToolDef (scan_range_tiles, scan_cone_degrees,
## surface_scan_radius_tiles); `swing_interval` is the minimum time between scans.
##
## Combat (R4; Stalker, Dec 15: "we need to unequip the prospector when combat starts, currently
## if you have it out on battle start it'll keep displaying"): when a fight starts with the
## prospector in hand, Rascal puts it away and takes the sword (or, without one, the next tool on
## the belt), and its aim cone, pulse, ore symbols, HUD line and controls hint all go. While the
## fight lasts it can't scan and shows nothing even if it ends up in hand. After the fight it
## stays put away: the player picks it again as usual (key 2, the hotbar or the pack).

const SURFACE_DEPOSIT_GROUP := &"mineral_deposit"
## Seconds the HUD line stays up after a reading while another tool is selected.
const READING_HOLD := 4.0
const STRENGTH_WORDS := ["no", "FAINT", "MODERATE", "STRONG"]

var context: WorldContext
var mode: ProspectorScan.Mode = ProspectorScan.Mode.UNDERGROUND
var last_reading: ProspectorScan.Reading

var _cooldown := 0.0
var _since_reading := INF
var _view: ProspectorView
var _symbols: ProspectorSymbols
var _ore_overlay: HiddenOreOverlay
var _panel: PanelContainer
var _label: Label
var _in_combat := false


func setup(p_context: WorldContext) -> void:
	context = p_context
	mode = ProspectorScan.Mode.SURFACE if context.kind == &"surface" else ProspectorScan.Mode.UNDERGROUND

	_view = ProspectorView.new()
	_view.rascal = context.rascal
	context.overlay_root.add_child(_view)

	_symbols = ProspectorSymbols.new()
	_symbols.rascal = context.rascal
	context.overlay_root.add_child(_symbols)

	_ore_overlay = HiddenOreOverlay.new()
	_ore_overlay.bind(context.terrain)
	context.overlay_root.add_child(_ore_overlay)

	_panel = Hud.message_panel()
	_panel.name = "ProspectorReadout"
	_label = Hud.make_message_label("", &"HudPrompt")
	_panel.add_child(_label)
	context.hud.add_readout(_panel)
	if not Events.combat_started.is_connected(_on_combat_started):
		Events.combat_started.connect(_on_combat_started)
		Events.combat_ended.connect(_on_combat_ended)
	_refresh_hud()


func _exit_tree() -> void:
	if Events.combat_started.is_connected(_on_combat_started):
		Events.combat_started.disconnect(_on_combat_started)
		Events.combat_ended.disconnect(_on_combat_ended)
	if context != null and is_instance_valid(context.hud):
		context.hud.set_control_hint(&"prospector", "")


## True while a fight is on: the prospector is put away and shows nothing.
func in_combat() -> bool:
	if _in_combat:
		return true
	var hotbar: HudHotbar = context.hud.hotbar if context != null and is_instance_valid(context.hud) else null
	return hotbar != null and hotbar.in_combat_mode()


func _on_combat_started(_opening: int) -> void:
	_in_combat = true
	put_away()


func _on_combat_ended(_outcome: int) -> void:
	_in_combat = false
	_refresh_hud()


## Puts the prospector away if it is in hand: the sword comes out instead (or, without one, the
## next tool on the belt; the guess for "unequip" while every tool lives on the belt), and its
## reading, cone, symbols and HUD line go. Returns the tool now in hand.
func put_away() -> ToolInstance:
	if context == null:
		return null
	var belt := context.tools
	if selected_prospector() != null:
		var other := _replacement(belt)
		if other != null:
			belt.select(belt.index_of(other))
	_view.stop()
	_view.show_aim = false
	_symbols.show_types([] as Array[StringName])
	_since_reading = INF
	_refresh_hud()
	return belt.selected()


## The tool to hold instead of the prospector: a weapon first, else the first other tool.
static func _replacement(belt: ToolBelt) -> ToolInstance:
	var fallback: ToolInstance = null
	for t in belt.tools:
		if t.def.tool_type == ToolDef.ToolType.WEAPON:
			return t
		if fallback == null and t.def.tool_type != ToolDef.ToolType.PROSPECTOR:
			fallback = t
	return fallback


## The selected prospector, or null if another tool is selected.
func selected_prospector() -> ToolInstance:
	if context == null:
		return null
	return context.tools.selected_of_type(ToolDef.ToolType.PROSPECTOR)


func _process(delta: float) -> void:
	if context == null:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_since_reading += delta
	if in_combat():
		_view.show_aim = false
		_refresh_hud()
		return
	var tool := selected_prospector()
	_view.show_aim = tool != null and mode == ProspectorScan.Mode.UNDERGROUND
	if tool != null:
		_view.aim_direction = context.rascal.aim_direction
		_view.range_tiles = tool.def.scan_range_tiles
		_view.cone_degrees = tool.def.scan_cone_degrees
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if context == null or not event.is_action_pressed(&"primary_action") or not context.rascal.input_enabled:
		return
	if selected_prospector() == null:
		return
	if scan() != null:
		get_viewport().set_input_as_handled()


## Performs one scan with the selected prospector. Underground it aims along `direction`
## (defaults to Rascal's mouse aim). Returns null if no prospector is selected or it is still
## cooling down.
func scan(direction: Vector2 = Vector2.ZERO) -> ProspectorScan.Reading:
	var tool := selected_prospector()
	if tool == null or _cooldown > 0.0 or in_combat():
		return null
	_cooldown = tool.def.swing_interval
	var origin := context.rascal.global_position
	var reading: ProspectorScan.Reading
	var aim := direction if direction != Vector2.ZERO else context.rascal.aim_direction
	if mode == ProspectorScan.Mode.SURFACE:
		var deposits := _surface_deposits()
		reading = ProspectorScan.scan_surface(context.terrain, origin, tool.def.surface_scan_radius_tiles,
				deposits[0], deposits[1])
	else:
		reading = ProspectorScan.scan_cone(context.terrain, origin, aim, tool.def.scan_range_tiles,
				tool.def.scan_cone_degrees)
	last_reading = reading
	_since_reading = 0.0
	_view.play(reading, aim)
	_symbols.show_types(reading.found)
	Events.prospect_reading.emit(reading.positive, reading.direction, event_strength(reading))
	_refresh_hud()
	return reading


## Strength sent with Events.prospect_reading (audio scales volume and tone with it).
static func event_strength(reading: ProspectorScan.Reading) -> int:
	if not reading.positive:
		return ProspectorScan.Strength.NONE
	if reading.mode == ProspectorScan.Mode.SURFACE:
		return ProspectorScan.Strength.MODERATE
	return reading.strength


## [positions, terrain ids] of surface deposit nodes. A node may set `mineral_id` (a TerrainDef
## id) so the prospector can show its symbol.
func _surface_deposits() -> Array:
	var positions: Array = []
	var ids: Array = []
	for node in get_tree().get_nodes_in_group(SURFACE_DEPOSIT_GROUP):
		if node is Node2D:
			positions.append((node as Node2D).global_position)
			var id: Variant = node.get("mineral_id")
			ids.append(StringName(id) if id != null else &"")
	return [positions, ids]


func _refresh_hud() -> void:
	var tool := selected_prospector() if not in_combat() else null
	context.hud.set_control_hint(&"prospector", "" if tool == null else (
			"Left click: scan around Rascal" if mode == ProspectorScan.Mode.SURFACE else "Left click: scan where the mouse points"))
	_panel.visible = tool != null or (_since_reading < READING_HOLD and not in_combat())
	if not _panel.visible:
		return
	_label.text = hud_text(last_reading, mode)
	# Green for a find, red for nothing, white before the first scan.
	var color := UiTokens.HUD_PROMPT
	if last_reading != null:
		color = ProspectorView.POSITIVE_COLOR if last_reading.positive else Color(1.0, 0.6, 0.55)
	_label.add_theme_color_override("font_color", color)


static func hud_text(reading: ProspectorScan.Reading, p_mode: ProspectorScan.Mode) -> String:
	if reading == null:
		if p_mode == ProspectorScan.Mode.SURFACE:
			return "Prospector (surface): click to find the nearest deposit"
		return "Prospector: aim with the mouse, click to scan"
	if reading.mode == ProspectorScan.Mode.SURFACE:
		if not reading.positive:
			return "Prospector: no deposits within %d tiles" % roundi(reading.range_tiles)
		return "Prospector: deposit found, follow the arrow"
	if reading.positive:
		var names := PackedStringArray()
		for id in reading.found:
			var item := Defs.terrain(id).drop_item
			names.append(item.display_name.to_lower() if item != null else String(id))
		var kinds := " (%s)" % ", ".join(names) if not names.is_empty() else ""
		return "Prospector: %s ore signal in that direction%s" % [STRENGTH_WORDS[reading.strength], kinds]
	return "Prospector: nothing in that direction"
