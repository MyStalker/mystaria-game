class_name SurvivalHud
extends VBoxContainer
## Rascal's vitals, top left (v05 painted HUD, Morrie's handoff, approved by Stalker Dec 15: "No
## more big bars across the scene. Rascal's portrait shows in the top left with some smaller,
## minimalistic bars that have no text unless moused over."):
##
##   VitalsPlate    the v05 washed plate (UiHudPlate): Rascal's portrait in the original party
##                  frame (his approved v05 crop, with the injury fill and status strips) and a
##                  level badge, then slim text-free Health and Mana bars (UiHudVitalBar) with
##                  their resource symbols. Health carries the status buildup (UiStatusOverlay,
##                  a band along its bottom edge) and Mana the translucent sprint reserve overlay.
##   SurvivalPlate  Food and Water in the same plate style, smaller. When combat starts the plate
##                  fades out and folds away over COMBAT_FADE_SECONDS (never pops); it fades back
##                  in when combat ends. Health and Mana never move.
##
## Hover or keyboard focus on a bar shows its value centred on it and a small name plate at the
## cursor (UiHudVitalBar). Below the plates: a status line (mana reserve in use, too exhausted to
## work, the message after sleeping) and, while F6 is on, buttons that refill or empty each stat.
## The sleep prompt is with the other "E:" prompts above the hotbar.

## Health and Mana: slim bars beside the portrait.
const BAR_WIDTH := 172.0
const BAR_HEIGHT := 14.0
## Food and Water: slimmer still, in the smaller plate.
const SMALL_BAR_WIDTH := 140.0
const SMALL_BAR_HEIGHT := 10.0
## The portrait in the party frame (the 72 canvas drawn at this size).
const PORTRAIT_SIZE := Vector2(86, 86)
## The food and water plate overlaps the main plate's soft bottom edge by this much.
const PLATE_TUCK := 5.0
## Seconds for food and water to fade out (or back in) when combat starts (or ends).
const COMBAT_FADE_SECONDS := 1.5
const STATS := [
	# stat, label, colour (functional colour tokens; the painted fills carry the same hues)
	[&"health", "Health", UiTokens.HEALTH],
	[&"mana", "Mana", UiTokens.MANA],
	[&"food", "Food", UiTokens.NOURISHMENT],
	[&"water", "Water", UiTokens.HYDRATION],
]
## The rows that fold away in combat.
const OUT_OF_COMBAT_ONLY: Array[StringName] = [&"food", &"water"]
## Small resource symbol per stat (assets/ui/icons/resources). The name shows in the hover plate.
const SYMBOLS := {
	&"health": "icon_resource_health",
	&"mana": "icon_resource_mana",
	&"food": "icon_resource_nourishment",
	&"water": "icon_resource_hydration",
}
const SHIMMER_SYMBOL := "icon_resource_shimmer"
const SYMBOL_SIZE := Vector2(18, 18)
const SMALL_SYMBOL_SIZE := Vector2(15, 15)
const ROW_SEPARATION := 9.0
## Which painted fill each stat uses (assets/ui/bars).
const BAR_KINDS := {
	&"health": &"health",
	&"mana": &"mana",
	&"food": &"nourishment",
	&"water": &"hydration",
}
const SHIMMER_COLOR := UiTokens.SHIMMER

var feature: SurvivalFeature
var _bars := {}
## stat -> the row (symbol + bar). Food and water rows fade with their plate.
var _rows := {}
## Tactical combat layout: food and water folded away (TACTICAL_COMBAT_DESIGN). Set at once;
## the look follows over COMBAT_FADE_SECONDS.
var combat_layout := false
## 0 = exploration layout, 1 = combat layout; eases toward combat_layout each frame.
var combat_blend := 0.0
var _health_label: Label
var _health_symbol: TextureRect
var _status: Label
var _debug_row: HFlowContainer
## Sprint reserve, drawn over the mana bar.
var sprint_bar: ProgressBar
## Status buildup (frost...) as a translucent band along the health bar's bottom edge (its icon
## is on the portrait's corner, with the portrait's status strip).
var status_overlay: UiStatusOverlay
## The main plate (portrait, Health, Mana) and the food and water plate with its fold wrapper.
var vitals_plate: UiHudPlate
var survival_plate: UiHudPlate
var _survival_fold: Control
## Rascal's portrait (UiInitiativePortrait drawn larger) and its level badge.
var portrait: UiInitiativePortrait
var level_badge: Label


func _init() -> void:
	name = "SurvivalHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_theme_constant_override("separation", 0)

	vitals_plate = UiHudPlate.new()
	vitals_plate.name = "VitalsPlate"
	vitals_plate.padding = [7, 7, 18, 7]
	vitals_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(vitals_plate)
	var main_row := HBoxContainer.new()
	main_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_row.add_theme_constant_override("separation", 10)
	vitals_plate.add_child(main_row)
	main_row.add_child(_make_portrait())
	var main_col := _column()
	main_col.alignment = BoxContainer.ALIGNMENT_CENTER
	main_row.add_child(main_col)

	# Food and water: a smaller plate under the main one, its bars lined up with Health and Mana.
	_survival_fold = Control.new()
	_survival_fold.name = "SurvivalFold"
	_survival_fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_survival_fold.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(_survival_fold)
	survival_plate = UiHudPlate.new()
	survival_plate.name = "SurvivalPlate"
	survival_plate.padding = [12, 7, 16, 8]
	_survival_fold.add_child(survival_plate)
	var small_col := _column()
	small_col.add_theme_constant_override("separation", 7)
	survival_plate.add_child(small_col)

	for i in STATS.size():
		var s: Array = STATS[i]
		var small: bool = s[0] in OUT_OF_COMBAT_ONLY
		var row := HBoxContainer.new()
		row.name = "%sRow" % s[1]
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 7)
		(small_col if small else main_col).add_child(row)
		var label := Label.new()
		label.text = s[1]
		label.visible = false  # kept for the accessible name; the symbol and the hover plate show
		row.add_child(label)
		var symbol := TextureRect.new()
		symbol.name = "Symbol"
		symbol.texture = UiTheme.tex(SYMBOLS[s[0]])
		symbol.custom_minimum_size = SMALL_SYMBOL_SIZE if small else SYMBOL_SIZE
		symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(symbol)
		var bar := UiHudVitalBar.new()
		bar.name = "%sBar" % s[1]
		bar.kind = BAR_KINDS[s[0]]
		bar.stat_label = s[1]
		bar.custom_minimum_size = Vector2(SMALL_BAR_WIDTH, SMALL_BAR_HEIGHT) if small else Vector2(BAR_WIDTH, BAR_HEIGHT)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.tooltip_text = s[1]
		bar.value_font_size = UiTokens.HUD_VITAL_VALUE_FONT
		row.add_child(bar)
		_rows[s[0]] = row
		_bars[s[0]] = bar
		if s[0] == &"health":
			_health_label = label
			_health_symbol = symbol
			status_overlay = UiStatusOverlay.new()
			# A band along the bar's bottom edge; the icon is on the portrait's corner.
			status_overlay.inset = Vector2(2, 2)
			status_overlay.band = 0.45
			status_overlay.icons = false
			bar.add_child(status_overlay)
		elif s[0] == &"mana":
			sprint_bar = _make_sprint_overlay()
			bar.add_child(sprint_bar)

	_status = _label("")
	_status.name = "StatusLine"
	_status.add_theme_color_override("font_color", Color("ffd27a"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 280
	_status.visible = false
	add_child(_status)

	_debug_row = HFlowContainer.new()
	_debug_row.add_theme_constant_override("h_separation", 3)
	_debug_row.custom_minimum_size.x = 300
	for pair in [["HP", &"health"], ["MP", &"mana"], ["Sprint", &"sprint"], ["Food", &"food"],
			["Water", &"water"], ["All (F7)", &"all"]]:
		var b := Button.new()
		b.text = "+" + pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(_on_restore.bind(pair[1]))
		_debug_row.add_child(b)
	for pair in [["Food", &"food"], ["Water", &"water"], ["MP", &"mana"], ["Sprint", &"sprint"]]:
		var b := Button.new()
		b.text = "0 " + pair[0]
		b.tooltip_text = "Debug: empty %s" % pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(_on_empty.bind(pair[1]))
		_debug_row.add_child(b)
	add_child(_debug_row)
	_layout_survival_plate()


func _column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", ROW_SEPARATION)
	return col


func _make_portrait() -> Control:
	portrait = UiInitiativePortrait.new()
	portrait.name = "Portrait"
	portrait.portrait_id = "portrait_rascal"
	portrait.portrait_texture = UiInitiativePortrait.rascal_crop()
	portrait.party = true
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.focus_mode = Control.FOCUS_NONE
	portrait.mouse_filter = Control.MOUSE_FILTER_PASS
	portrait.tooltip_text = "Rascal"
	# Level badge: a small dark plate with the gold number over the frame's bottom-right corner
	# (a code placeholder in the v05 look until Morrie paints one).
	level_badge = Label.new()
	level_badge.name = "LevelBadge"
	level_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_badge.add_theme_font_override("font", UiTheme.heading_font())
	level_badge.add_theme_font_size_override("font_size", UiTokens.HUD_LEVEL_BADGE_FONT)
	level_badge.add_theme_color_override("font_color", UiTokens.GOLD)
	var box := StyleBoxFlat.new()
	box.bg_color = UiTokens.HUD_LEVEL_BADGE_BG
	box.set_corner_radius_all(4)
	box.border_color = Color(UiTokens.GOLD, 0.35)
	box.set_border_width_all(1)
	box.content_margin_left = 3
	box.content_margin_right = 3
	level_badge.add_theme_stylebox_override("normal", box)
	level_badge.custom_minimum_size = UiTokens.HUD_LEVEL_BADGE_SIZE
	level_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	level_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	level_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	level_badge.offset_right = -1
	level_badge.offset_bottom = -1
	portrait.add_child(level_badge)
	return portrait


## Places the food and water plate under the main plate, indented so its symbols and bars line up
## under Health's and Mana's (the main plate's padding, the portrait and the row gap).
func _layout_survival_plate() -> void:
	var symbol_x: float = vitals_plate.padding[0] + PORTRAIT_SIZE.x + 10.0
	var x := symbol_x - float(survival_plate.padding[0]) + (SYMBOL_SIZE.x - SMALL_SYMBOL_SIZE.x) * 0.5
	# Tucked up over the plates' soft transparent edges so the two read as one group.
	survival_plate.position = Vector2(maxf(x, 0.0), -PLATE_TUCK)
	survival_plate.size = survival_plate.get_combined_minimum_size()
	_apply_blend()


## Switches between the exploration and tactical combat layouts. The change animates over
## COMBAT_FADE_SECONDS; `instant` snaps (map loads).
func set_combat_layout(on: bool, instant: bool = false) -> void:
	combat_layout = on
	if instant:
		combat_blend = 1.0 if on else 0.0
	_apply_blend()


## Opacity of a stat's row right now (1 shown, 0 folded away). For tests.
func row_opacity(stat: StringName) -> float:
	var a := (_rows[stat] as Control).modulate.a
	if stat in OUT_OF_COMBAT_ONLY:
		a *= survival_plate.modulate.a
	return a


func _apply_blend() -> void:
	# Smoothstep: the fade starts and ends gently.
	var t := combat_blend * combat_blend * (3.0 - 2.0 * combat_blend)
	# Fade a little ahead of the fold so the plate is mostly gone before the space closes.
	survival_plate.modulate.a = clampf(1.0 - t * 1.25, 0.0, 1.0)
	var plate := survival_plate.get_combined_minimum_size()
	_survival_fold.custom_minimum_size = Vector2(survival_plate.position.x + plate.x, (plate.y - PLATE_TUCK) * (1.0 - t))
	# Clip only while folding, so a bar's hover name plate is never cut off.
	_survival_fold.clip_contents = t > 0.001
	_survival_fold.visible = t < 0.999
	for stat in OUT_OF_COMBAT_ONLY:
		(_rows[stat] as Control).visible = t < 0.999
	if sprint_bar != null:
		sprint_bar.modulate.a = 1.0 - t


func _make_sprint_overlay() -> ProgressBar:
	# The translucent sprint reserve overlay over the mana bar (never a separate bar): same canvas
	# as the mana bar, clipped at the reserve.
	var b := UiResourceBar.new()
	b.name = "SprintReserve"
	b.kind = &"sprint"
	b.bare = true
	b.custom_minimum_size = Vector2.ZERO
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.tooltip_text = "Sprint reserve"
	return b


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	l.add_theme_color_override("font_color", UiTokens.TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(delta: float) -> void:
	var target := 1.0 if combat_layout else 0.0
	if combat_blend != target:
		combat_blend = move_toward(combat_blend, target, delta / COMBAT_FADE_SECONDS)
		_apply_blend()
	if feature == null or feature.stats == null:
		return
	var st := feature.stats
	if status_overlay.statuses != st.statuses:
		status_overlay.statuses = st.statuses
		portrait.statuses = st.statuses
	for s in STATS:
		var bar: ProgressBar = _bars[s[0]]
		bar.max_value = st.get_max(s[0])
		bar.value = st.get_value(s[0])
		(bar as UiResourceBar).value_text = "%d / %d" % [ceili(st.get_value(s[0])), roundi(st.get_max(s[0]))]
	# Shimmer: once the reserve is active the health bar shows Shimmer HP (purple).
	var shimmer_active := st.shimmer_state == 2
	var hb := _bars[&"health"] as UiHudVitalBar
	hb.kind = &"shimmer" if shimmer_active else &"health"
	hb.stat_label = "Shimmer Guard" if shimmer_active else "Health"
	_health_label.text = "Shimmer" if shimmer_active else "Health"
	_health_symbol.texture = UiTheme.tex(SHIMMER_SYMBOL if shimmer_active else SYMBOLS[&"health"])
	# Text equivalent of the status overlay (never colour alone): each status, severity, buildup.
	# Kept on the bar for accessibility and shown in the portrait's tooltip; the bar itself pops
	# no tooltip (its hover plate holds just the name).
	var status_text := UiStatusOverlay.describe(st.statuses.entries()) if not st.statuses.is_empty() else ""
	hb.tooltip_text = hb.stat_label + ("\n" + status_text if status_text != "" else "")
	if shimmer_active:
		hb.max_value = st.max_shimmer()
		hb.value = st.shimmer
		hb.value_text = "%d / %d" % [ceili(st.shimmer), roundi(st.max_shimmer())]
	elif combat_layout:
		# In combat the Shimmer Guard waiting behind health is shown on the same bar.
		hb.value_text += "  +%d" % ceili(st.shimmer) if st.shimmer_state == 1 else "  (broken)"
	sprint_bar.max_value = st.max_sprint_reserve()
	sprint_bar.value = st.sprint_reserve
	for s in STATS:
		(_bars[s[0]] as UiHudVitalBar).sync_reveal()
	# Portrait: red rising as health is lost (Shimmer purple while the Guard is up), level badge.
	if shimmer_active:
		portrait.injury = 1.0 - st.shimmer / maxf(st.max_shimmer(), 1.0)
	else:
		portrait.injury = 1.0 - st.health / maxf(st.max_health(), 1.0)
	portrait.injury_shimmer = shimmer_active
	var level := HeroSheet.get_persistent().level
	level_badge.text = str(level)
	portrait.tooltip_text = "Rascal, level %d" % level + ("\n" + status_text if status_text != "" else "")

	var lines := PackedStringArray()
	if not st.can_work(1.0):
		lines.append("Too exhausted to work")
	elif st.is_using_mana_reserve():
		lines.append("Out of %s: work draws on mana" % ("food and water" if st.food <= 0.0 and st.water <= 0.0 else ("food" if st.food <= 0.0 else "water")))
	if feature.rest_message_time > 0.0:
		lines.append(feature.rest_message)
	_status.text = "\n".join(lines)
	_status.visible = not lines.is_empty()
	_debug_row.visible = DebugFlags.is_on(&"danger_range")


func _on_restore(stat: StringName) -> void:
	feature.stats.debug_restore(stat)


func _on_empty(stat: StringName) -> void:
	feature.stats.debug_set(stat, 0.0)
