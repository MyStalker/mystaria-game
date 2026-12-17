class_name Hud
extends CanvasLayer
## The in-game HUD. It owns the layout; features and the HUD's own widgets fill its regions:
##
##   top left      add_vitals()        Rascal's portrait with slim Health and Mana bars on the v05
##                                     washed plate, food and water on a smaller plate under it
##                                     (they fade away in combat; health and mana never move)
##                 add_panel()         anything a feature wants in the left column, under the
##                                     vitals (a Label gets the hint style on a message pill)
##   top centre    add_alert()         structural warnings
##   top right     add_corner_panel()  the circular minimap, then quest_tracker (the active
##                                     bounty, Questie style), the seed label and the F1 info text
##   bottom centre show_hint()         short messages ("Inventory full", "Tools repaired")
##                 add_prompt()        "E: ..." prompts (a Label gets the prompt style on a pill
##                                     that shows and hides with it)
##                 add_readout()       the selected tool's result line (prospector readings)
##                 set_control_hint()  one line of controls for what is selected
##                 HudHotbar           the one hotbar (native 1080p): tools out of combat, every
##                                     action in combat, item buttons, hands, rebindable keys
##   right edge    HudXpFeed           a slim XP bar for a moment when any track gains XP
##   centre        HudInventoryWindow  the pack, Shimmer, tools and character page (Tab or I)
##                 show_tutorial()     a tutorial window (HudTutorialWindow)
##
## Every region is native 1920x1080 under native_root, a UiScaleRoot that follows the player's
## UI scale (pause menu); text follows the text scale through the shared UiTheme. Prompts, hints,
## the controls line and alerts use the theme's HudPrompt / HudHint / HudControls / HudAlert
## styles on HudMessage pills (F5). Nothing on the HUD uses the old 1280x720 layout any more (S12).
##
## Sound, UI scale and text scale live in the pause menu (Escape, autoload PauseMenu).
##
## Notifications never cover an open panel (R4 toasts): every panel that takes screen space is an
## occupant of `placement` (HudPlacement), and the notification stacks (the XP feed, the top-centre
## alerts with the level-up notice, the hints, prompts and readouts above the dock) take the first
## free place from their usual spot each frame, sliding lower (or higher, above the dock) past what
## is open and back when it closes.
##
## Passive widgets ignore the mouse, so pointer_over_ui() is only true over real controls
## (buttons, sliders, open windows). Mouse-driven features check it so a click on a button
## doesn't also swing the pickaxe.

const MARGIN := 12
## The hotbar sits this far left of centre (0: centred).
const HOTBAR_SHIFT := 0.0
## Room the combat log takes at the bottom right in combat (its width, margin and a gap).
const COMBAT_LOG_ROOM := 406.0
## Gap between the native HUD windows and the screen edge (1080p pixels).
const NATIVE_MARGIN := 18
const PANEL_COLOR := Color(0.08, 0.07, 0.1, 0.78)
const TEXT_DIM := Color(0.78, 0.76, 0.72)
const HINT_COLOR := Color(1.0, 0.82, 0.55)
## Order of the controls line. Keys not listed come just before the HUD's own entry.
const CONTROL_ORDER: Array[StringName] = [&"mining", &"prospector", &"structure"]

var context: WorldContext:
	set(v):
		context = v
		_bind_context()

## The hotbar: overworld tools, combat actions, item buttons, keys (HudHotbar).
var hotbar: HudHotbar
var inventory_window: HudInventoryWindow
## Pops up the XP bar of whichever track just gained experience (combat or a skill).
var xp_feed: HudXpFeed
## The active quest under the minimap (HudQuestTracker).
var quest_tracker: HudQuestTracker
var level_up_notice: HudLevelUpNotice
## The tutorial window showing now, or null.
var tutorial_window: HudTutorialWindow

## What takes screen space now and where notifications may go (HudPlacement).
var placement: HudPlacement

## Root for widgets built for the 1920x1080 base with the shared UiTheme: every HUD region. A
## UiScaleRoot, so it follows the UI scale setting.
var native_root: Control

var _vitals: VBoxContainer
var _panels: VBoxContainer
var _corner: VBoxContainer
var _alerts: VBoxContainer
var _bottom: VBoxContainer
var _prompts: VBoxContainer
var _readouts: VBoxContainer
var _hint: Label
var _hint_time := 0.0
var _controls: Label
var _hint_pill: PanelContainer
var _controls_pill: PanelContainer
## Keeps the bottom column (prompts, readouts, controls line) above the hotbar.
var _hotbar_spacer: Control
## Lifts the hints, prompts and readouts above a panel open over their place (HudPlacement).
var _message_lift: Control
var _alerts_margin: MarginContainer
var _control_hints: Dictionary = {}
var _debug_label: Label
var _seed_label: Label


func _ready() -> void:
	layer = 10
	native_root = UiScaleRoot.new()
	native_root.name = "NativeUi"
	UiTheme.apply(native_root)
	add_child(native_root)
	placement = HudPlacement.new(native_root, NATIVE_MARGIN)
	var left := _region(Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_BEGIN, native_root, NATIVE_MARGIN)
	left.add_theme_constant_override("separation", 8)
	# Top left (v05): the vitals plate first, the feature panels under it. No more big bars at the
	# bottom left (Stalker, Dec 15).
	_vitals = _column(left)
	_vitals.name = "Vitals"
	_panels = _column(left)
	_panels.add_theme_constant_override("separation", 6)
	placement.occupy(&"vitals", _vitals)
	placement.occupy(&"side_panels", _panels)
	_corner = _region(Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN, native_root, NATIVE_MARGIN)
	_corner.name = "Corner"
	_corner.add_theme_constant_override("separation", 10)
	_alerts = _region(Control.SIZE_SHRINK_CENTER, Control.SIZE_SHRINK_BEGIN, native_root, NATIVE_MARGIN)
	_alerts.name = "Alerts"
	_alerts_margin = _alerts.get_parent() as MarginContainer
	# Notifications give way to each other too: the alerts first, then the messages above the
	# dock, then the XP feed (which avoids both).
	placement.occupy(&"alerts", _alerts)
	_bottom = _region(Control.SIZE_SHRINK_CENTER, Control.SIZE_SHRINK_END, native_root, NATIVE_MARGIN)
	_bottom.name = "Bottom"
	_bottom.add_theme_constant_override("separation", UiTokens.SPACE_S)

	_hint = make_message_label("", &"HudHint")
	_hint.name = "Hint"
	_hint_pill = _pill(_hint, _bottom)
	_hint_pill.name = "HintPill"
	_hint.visible = false
	_prompts = _column(_bottom)
	_prompts.name = "Prompts"
	_prompts.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	_readouts = _column(_bottom)
	_readouts.name = "Readouts"
	_message_lift = Control.new()
	_message_lift.name = "MessageLift"
	_message_lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_lift.visible = false
	_bottom.add_child(_message_lift)
	_controls = make_message_label("", &"HudControls")
	_controls.name = "Controls"
	_controls_pill = _pill(_controls, _bottom)
	_controls_pill.name = "ControlsPill"
	# v05 dock: the hint line just above the dock sits on the washed plate like the dock's own
	# message line (HUD dock brief; the only dock change in this file).
	_controls_pill.add_theme_stylebox_override("panel", HudDockStyle.make(HudDockSkin.PLATE, Color.WHITE, Vector4(24, 5, 24, 6)))
	_hotbar_spacer = Control.new()
	_hotbar_spacer.name = "HotbarSpace"
	_hotbar_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_spacer.custom_minimum_size = Vector2(0, 150)
	_bottom.add_child(_hotbar_spacer)
	placement.occupy(&"controls_line", _controls_pill)
	placement.occupy(&"messages", _message_block)
	set_control_hint(&"hud", "Tab: pack    F10: test and debug settings")

	hotbar = HudHotbar.new()
	hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	native_root.add_child(hotbar)
	hotbar.attach_overlays(native_root)
	placement.occupy(&"dock", hotbar)
	placement.occupy(&"hotbar_menu", hotbar.menu)
	placement.occupy(&"hotbar_banner", hotbar.banner)
	placement.occupy(&"flow_panel", hotbar.flow_panel)

	xp_feed = HudXpFeed.new()
	xp_feed.placement = placement
	native_root.add_child(xp_feed)

	inventory_window = HudInventoryWindow.new()
	inventory_window.visible = false
	var centre := CenterContainer.new()
	centre.name = "Centre"
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	native_root.add_child(centre)
	centre.add_child(inventory_window)
	placement.occupy(&"pack_window", inventory_window)

	# Level-up notice (top centre): opens the pack window's Level Up page.
	level_up_notice = HudLevelUpNotice.new(inventory_window.open_level_up)
	add_alert(level_up_notice)

	quest_tracker = HudQuestTracker.new()
	quest_tracker.size_flags_horizontal = Control.SIZE_SHRINK_END
	_corner.add_child(quest_tracker)
	placement.occupy(&"quest_tracker", quest_tracker)

	_seed_label = make_label("", 16)
	_seed_label.name = "SeedLabel"
	_seed_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_seed_label.visible = DebugFlags.is_on(&"seed")
	_corner.add_child(_seed_label)
	placement.occupy(&"seed_label", _seed_label)
	_debug_label = make_label("", 16)
	_debug_label.name = "DebugInfo"
	_debug_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug_label.visible = DebugFlags.is_on(&"info_panel")
	_corner.add_child(_debug_label)
	placement.occupy(&"debug_info", _debug_label)
	DebugFlags.changed.connect(_on_debug_flag)
	_bind_context()


# --- Regions ----------------------------------------------------------------------------------

## Adds a full-screen widget built for the 1920x1080 base (the tactical combat HUD).
func add_native_child(control: Control) -> Control:
	native_root.add_child(control)
	return control


## Adds a widget to the top-left column. Returns it for chaining. Native 1080p: a Label gets the
## hint style on a message pill that shows and hides with it; other controls go in as they are.
func add_panel(control: Control) -> Control:
	if control is Label:
		_style_message(control, &"HudHint")
		(control as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_pill(control, _panels)
	else:
		_panels.add_child(control)
	return control


## Adds Rascal's vitals plate at the top left (native 1080p widget).
func add_vitals(control: Control) -> Control:
	_vitals.add_child(control)
	return control


## Hides (or shows again) the overworld tool UI as a group during tactical combat: the tool
## readouts (prospector), the structural alerts and the controls line (the combat log takes the
## bottom-right corner). The hotbar stays: combat switches its tabs.
func set_tool_panels_hidden(hidden: bool) -> void:
	for c: Control in [_readouts, _alerts, _controls]:
		if c != null:
			c.visible = not hidden


## Inside an illustrated interior (the attic): only the vitals, the pack window, tutorials and
## alerts stay over the painted room; the hotbar, minimap, quest tracker, side panels, hints and
## controls line give way so nothing world-only covers the art or its clickable objects.
func set_interior_mode(on: bool) -> void:
	for c: Control in [hotbar, _corner, _panels, _bottom, xp_feed]:
		if c != null:
			c.visible = not on


## True while an illustrated interior has the world HUD folded away.
func interior_mode() -> bool:
	return hotbar != null and not hotbar.visible


## True while the overworld tool UI is closed: in combat the hotbar's Tools tab gives way to the
## Combat tab.
func tool_panels_hidden() -> bool:
	return (_controls != null and not _controls.visible) or (hotbar != null and hotbar.in_combat_mode())


## Keeps the hotbar centred a little above the bottom edge, and the bottom column (hints, prompts,
## the prospector readout, the controls line) just above it, centred over the hotbar.
func _place_hotbar() -> void:
	if hotbar == null:
		return
	var w := hotbar.get_combined_minimum_size().x
	var area := native_root.size
	var x := roundf((area.x - w) * 0.5) - HOTBAR_SHIFT
	if hotbar.in_combat_mode():
		# The vitals moved to the top left in v05, so the wider Combat tab stays centred like the
		# v05 reference unless that would run under the combat log; then it moves left just enough.
		var right := area.x - COMBAT_LOG_ROOM
		if x + w > right:
			x = maxf(float(NATIVE_MARGIN), roundf(right - w))
	hotbar.position = Vector2(x, area.y - hotbar.size.y - 14)
	var frame_h := hotbar.frame.size.y if hotbar.frame.size.y > 0 else 220.0
	# Bottom margin of the column (NATIVE_MARGIN) plus this spacer clears the hotbar by 6 px.
	_hotbar_spacer.custom_minimum_size.y = maxf(frame_h + 14 + 6 - NATIVE_MARGIN, 0.0)
	_fit_controls_line(area.x)


## The controls line wraps onto a second line when it would run past the screen edges (small
## windows, large UI or text scale) instead of running off screen.
func _fit_controls_line(area_w: float) -> void:
	var room := area_w - 2.0 * NATIVE_MARGIN - 2.0 * UiTokens.SPACE_XL
	var font := _controls.get_theme_font("font")
	var fs := _controls.get_theme_font_size("font_size")
	var wide := font != null and font.get_string_size(_controls.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room
	var mode := TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	if _controls.autowrap_mode != mode:
		_controls.autowrap_mode = mode
	var w := room if wide else 0.0
	if not is_equal_approx(_controls.custom_minimum_size.x, w):
		_controls.custom_minimum_size.x = w


## Adds a widget to the top-right corner (the minimap), above the quest tracker and the seed and
## debug text. Native 1080p.
func add_corner_panel(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_SHRINK_END
	_corner.add_child(control)
	placement.occupy(StringName("corner_%s" % control.name), control)
	_corner.move_child(quest_tracker, -1)
	_corner.move_child(_seed_label, -1)
	_corner.move_child(_debug_label, -1)
	return control


## Adds a warning widget at the top centre (structural warnings).
func add_alert(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_alerts.add_child(control)
	return control


## Adds an "E: ..." prompt above the tool bar. The feature shows and hides it. A Label gets the
## prompt style (HudPrompt) on a message pill that follows its visibility; anything else goes in
## as it is.
func add_prompt(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if control is Label:
		_style_message(control, &"HudPrompt")
		_pill(control, _prompts)
	else:
		_prompts.add_child(control)
	return control


## Adds a result line for the selected tool, directly above the tool bar (prospector readings).
func add_readout(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_readouts.add_child(control)
	return control


# --- Messages ---------------------------------------------------------------------------------

## Shows a short message above the tool bar for a few seconds (repeats refresh the timer). Native
## hint style on a message pill.
func show_hint(text: String, seconds: float = 2.0) -> void:
	_hint.text = text
	_hint.visible = not text.is_empty()
	_hint_time = seconds


## The message showing now, or "" when there is none.
func hint_text() -> String:
	return _hint.text if _hint.visible else ""


## Sets (or with "" removes) one entry of the controls line under the tool bar.
func set_control_hint(key: StringName, text: String) -> void:
	if _control_hints.get(key, "") == text:
		return
	if text.is_empty():
		_control_hints.erase(key)
	else:
		_control_hints[key] = text
	# Left mouse first, then right mouse, anything else, and the HUD's own keys last.
	var keys := _control_hints.keys()
	keys.sort_custom(func(a: StringName, b: StringName) -> bool: return _control_rank(a) < _control_rank(b))
	var parts := PackedStringArray()
	for k: StringName in keys:
		parts.append(_control_hints[k])
	_controls.text = "    ".join(parts)


static func _control_rank(key: StringName) -> int:
	if key == &"hud":
		return 1000
	var i := CONTROL_ORDER.find(key)
	return i if i >= 0 else 500


func controls_text() -> String:
	return _controls.text


## True while the mouse is over a real control (button, slider, open window). Mouse-driven
## features skip their action then, so clicking the HUD never digs or places a support.
func pointer_over_ui() -> bool:
	return is_pointer_over_ui(get_viewport())


static func is_pointer_over_ui(viewport: Viewport) -> bool:
	return viewport != null and viewport.gui_get_hovered_control() != null


# --- Shared look ------------------------------------------------------------------------------

static func panel_style(color: Color = PANEL_COLOR, margin: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	style.set_content_margin_all(margin)
	return style


## Gives a button a clear outline on the HUD's dark panels and keeps it out of keyboard focus
## (so Space, Enter and typing never press it).
static func style_button(b: BaseButton, font_size: int = 13) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.set_border_width_all(1)
		box.set_content_margin_all(5)
		box.content_margin_left = 9
		box.content_margin_right = 9
		match state:
			"normal":
				box.bg_color = Color(0.2, 0.19, 0.24)
				box.border_color = Color(0.48, 0.46, 0.55)
			"hover":
				box.bg_color = Color(0.28, 0.26, 0.33)
				box.border_color = Color(0.8, 0.76, 0.6)
			"pressed":
				box.bg_color = Color(0.36, 0.31, 0.2)
				box.border_color = Color(1.0, 0.86, 0.45)
			"disabled":
				box.bg_color = Color(0.11, 0.11, 0.14, 0.7)
				box.border_color = Color(0.3, 0.3, 0.36)
		b.add_theme_stylebox_override(state, box)


## A Label in one of the theme's native HUD message styles (HudPrompt, HudHint, HudControls,
## HudAlert). Live text; ignores the mouse.
static func make_message_label(text: String, variation: StringName = &"HudPrompt") -> Label:
	var l := Label.new()
	l.text = text
	_style_message(l, variation)
	return l


## The theme's message pill (night backing, thin gold edge) for a readout or custom message.
static func message_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = &"HudMessage"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func _style_message(l: Label, variation: StringName) -> void:
	# Drop the old 1280x720 look (outline, size, colour overrides) so the theme style shows.
	for c in ["font_color", "font_outline_color"]:
		l.remove_theme_color_override(c)
	l.remove_theme_font_size_override("font_size")
	l.remove_theme_constant_override("outline_size")
	l.theme_type_variation = variation
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Outlined label style, kept for the debug seed and info labels. HUD regions use make_message_label().
static func make_label(text: String, font_size: int = 13, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	style_label(l, font_size, color)
	return l


static func style_label(l: Label, font_size: int = 13, color: Color = Color.WHITE) -> void:
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Internals --------------------------------------------------------------------------------

## Puts `label` on a message pill in `parent`. The pill shows only while the label is visible and
## has text, and goes away with it.
func _pill(label: Label, parent: Control) -> PanelContainer:
	var pill := MessagePill.new()
	pill.size_flags_horizontal = label.size_flags_horizontal if label.size_flags_horizontal != Control.SIZE_FILL \
			else Control.SIZE_SHRINK_CENTER
	if parent == _panels:
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_child(label)
	parent.add_child(pill)
	pill.sync()
	return pill


## A HudMessage pill around one Label that mirrors the label's visibility (features show and hide
## their prompt label, not the pill).
class MessagePill:
	extends PanelContainer

	func _init() -> void:
		theme_type_variation = &"HudMessage"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func sync() -> void:
		var l := get_child(0) as Label if get_child_count() > 0 else null
		if l == null:
			queue_free()
			return
		var show := l.visible and not l.text.is_empty()
		if visible != show:
			visible = show

	func _process(_delta: float) -> void:
		sync()


## A full-screen, mouse-transparent margin holding one column pinned to a corner or edge.
func _region(h_flag: int, v_flag: int, parent: Control = null, margin_px: int = MARGIN) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, margin_px)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else native_root).add_child(margin)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = h_flag
	box.size_flags_vertical = v_flag
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	return box


func _column(parent: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box


func _bind_context() -> void:
	if context == null or hotbar == null:
		return
	hotbar.context = context
	if context.carry_load == null:
		context.carry_load = CarryLoad.new(context.inventory, context.tools)
	inventory_window.bind(context.inventory, context.tools, context.carry_load)


func _on_debug_flag(flag: StringName, enabled: bool) -> void:
	if flag == &"info_panel":
		_debug_label.visible = enabled
	elif flag == &"seed":
		_seed_label.visible = enabled


## Tab (toggle_inventory) always closes the pack window, whatever has focus inside it (a slot, the
## search box, a page tab, the level-up buttons) and even mid-drag. It is caught here, before the
## GUI, because Godot's own focus navigation treats Tab as ui_focus_next and would swallow it
## before _unhandled_input (Stalker, Dec 17: "Make sure tab always closes menus opened by hitting
## tab"). Opening stays in _unhandled_input so a screen that owns the keyboard (the workshop)
## still keeps Tab from opening the pack over it. The only exception: a key bound to the pack that
## types (I) still types into a focused text field; Tab itself does not type in the search box,
## so it closes.
func _input(event: InputEvent) -> void:
	if inventory_window == null or not inventory_window.visible:
		return
	if not event.is_action_pressed(&"toggle_inventory"):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is TextEdit:
		return
	if focus is LineEdit and event is InputEventKey and not _is_tab_key(event as InputEventKey):
		return
	close_inventory_window()
	get_viewport().set_input_as_handled()


## Closes the pack window cleanly: cancels a drag in progress (the item stays where it was) and
## lets go of keyboard focus inside the window, so nothing hidden keeps Tab or the arrow keys.
func close_inventory_window() -> void:
	if inventory_window == null:
		return
	var vp := get_viewport()
	if vp != null:
		if vp.gui_is_dragging():
			vp.gui_cancel_drag()
		var focus := vp.gui_get_focus_owner()
		if focus != null and (focus == inventory_window or inventory_window.is_ancestor_of(focus)):
			focus.release_focus()
	inventory_window.visible = false


static func _is_tab_key(key: InputEventKey) -> bool:
	return key.keycode == KEY_TAB or key.physical_keycode == KEY_TAB


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_inventory"):
		if inventory_window.visible:
			close_inventory_window()
		else:
			inventory_window.visible = true
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		# Escape closes the open window first; with nothing open it reaches the pause menu.
		if tutorial_window != null and is_instance_valid(tutorial_window) and tutorial_window.visible:
			tutorial_window.dismiss()
			get_viewport().set_input_as_handled()
		elif inventory_window.visible:
			close_inventory_window()
			get_viewport().set_input_as_handled()


# --- Notification placement (R4 toasts) -------------------------------------------------------

## Keeps the top-centre alerts (structural warnings, the level-up notice) and the hints, prompts
## and readouts above the dock clear of any open panel: the alerts slide down past it, the
## messages above the dock rise past it. Both go back to their usual place when it closes.
func _place_messages() -> void:
	if placement == null:
		return
	# Top centre: preferred at the top edge, sliding down.
	var a := placement.rect_of(_alerts)
	var top := float(NATIVE_MARGIN)
	if a.has_area():
		var cur := float(_alerts_margin.get_theme_constant("margin_top"))
		var pref := Rect2(Vector2(a.position.x, a.position.y - cur + NATIVE_MARGIN), a.size)
		top = roundf(placement.find_spot(pref, HudPlacement.DOWN, Vector2.ZERO, [&"alerts", &"messages"]).y)
	if _alerts_margin.get_theme_constant("margin_top") != int(top):
		_alerts_margin.add_theme_constant_override("margin_top", int(top))
	# Above the dock: preferred just over the controls line, rising. The dock and the controls
	# line under the messages are their own column, so they don't count.
	var block := _message_block()
	var lift := 0.0
	var now := _message_lift.custom_minimum_size.y + _bottom.get_theme_constant("separation") \
			if _message_lift.visible else 0.0
	if block.has_area():
		var pref := Rect2(block.position + Vector2(0, now), block.size)
		var spot := placement.find_spot(pref, HudPlacement.UP, Vector2.ZERO, [&"dock", &"controls_line", &"messages"])
		lift = maxf(0.0, roundf(pref.position.y - spot.y))
	var gap := float(_bottom.get_theme_constant("separation"))
	var want_visible := lift > 0.0
	var want_h := maxf(0.0, lift - gap)
	if _message_lift.visible != want_visible:
		_message_lift.visible = want_visible
	if not is_equal_approx(_message_lift.custom_minimum_size.y, want_h):
		_message_lift.custom_minimum_size.y = want_h


## The hints, prompts and readouts above the dock as one rect (root space; empty when none shows).
func _message_block() -> Rect2:
	var block := Rect2()
	for c: Control in [_hint_pill, _prompts, _readouts]:
		var r := placement.rect_of(c)
		if r.has_area():
			block = r if not block.has_area() else block.merge(r)
	return block


## How far the messages above the dock are lifted now (0: in their usual place).
func message_lift() -> float:
	return _message_lift.custom_minimum_size.y + _bottom.get_theme_constant("separation") \
			if _message_lift.visible else 0.0


## The top-centre alerts column's top edge now (root units).
func alerts_top() -> float:
	return float(_alerts_margin.get_theme_constant("margin_top"))


# --- Tutorials --------------------------------------------------------------------------------

## Shows a tutorial window (title, wrapped body, "Got it") at the top centre, replacing any shown.
## It closes on its button, on Escape, after `seconds` (0 = stays until closed), or via
## hide_tutorial(). Returns the window.
func show_tutorial(title: String, body: String, seconds: float = 0.0) -> HudTutorialWindow:
	hide_tutorial()
	tutorial_window = HudTutorialWindow.new()
	native_root.add_child(tutorial_window)
	tutorial_window.open(title, body, seconds)
	placement.occupy(&"tutorial", tutorial_window)
	return tutorial_window


## Closes the tutorial window, if one is showing.
func hide_tutorial() -> void:
	if tutorial_window != null and is_instance_valid(tutorial_window):
		tutorial_window.queue_free()
	tutorial_window = null
	placement.release(&"tutorial")


## True while a tutorial window is open.
func tutorial_visible() -> bool:
	return tutorial_window != null and is_instance_valid(tutorial_window) and tutorial_window.visible


func _process(delta: float) -> void:
	_place_hotbar()
	_place_messages()
	if _hint_time > 0.0:
		_hint_time -= delta
		if _hint_time <= 0.0:
			_hint.visible = false
	if context == null or context.rascal == null:
		return
	if _seed_label.visible:
		_seed_label.text = "Seed %s (%s)" % [str(context.terrain.metadata.get("seed", "-")), context.kind]
	if not _debug_label.visible:
		return
	var r := context.rascal
	var lines := PackedStringArray()
	lines.append("FPS %d" % Engine.get_frames_per_second())
	lines.append("Map %s  seed %s" % [context.kind, str(context.terrain.metadata.get("seed", "-"))])
	lines.append("Pos (%.1f, %.1f)  cell %s" % [r.global_position.x, r.global_position.y, Grid.world_to_cell(r.global_position)])
	lines.append("Speed %.2f tiles/s  %s" % [r.velocity.length() / Grid.TILE_SIZE, Rascal.MoveState.keys()[r.move_state]])
	lines.append("Facing %s" % FacingDir.name_of(r.facing))
	lines.append("Aim cell %s  %s" % [r.aim_cell, context.terrain.get_terrain(r.aim_cell).id])
	var tool := context.tools.selected()
	lines.append("Tool %s  durability %d/%d" % [tool.def.id, tool.durability, tool.def.max_durability] if tool else "Tool -")
	lines.append("Zoom %.2f" % context.camera.current_zoom_level())
	lines.append("Ctrl+F1 info  Ctrl+F2 grid  F3 sight  F4 stability  F5 ore  F10 panel")
	_debug_label.text = "\n".join(lines)
