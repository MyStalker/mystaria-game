class_name HomeBedPanel
extends UiFrame
## The attic bed (N04; PROGRESSION_RECOVERY_DESIGN "Home", "Home/recovery UI approval"). Opens
## over the attic when the bed is chosen: what sleeping here will restore (from survival's own
## PlayerStats.home_rest_preview), then Sleep, which calls the survival feature's existing
## rest_at_home(). Presentation only.
##
##   Bed
##   Sleep here to recover.
##   Health         40 / 151   ->   76 / 151
##   Mana           30 / 100   ->  100 / 100
##   Sprint reserve  5 / 25    ->   25 / 25
##   Shimmer       ...
##   Food and water are not restored.
##   (result line after sleeping)                    [Close] [Sleep]
##
## The approved bed also saves, manages training and refunds training, with rent, day and
## expiration previews. None of those systems exist in the game yet (no save, no training points
## or refunds, no day clock, rent or timed goods), so those actions are left out, not faked.

signal closed

## Stat id -> shown name, in order (colours from _colour).
const ROWS := [
	[&"health", "Health"],
	[&"mana", "Mana"],
	[&"sprint", "Sprint reserve"],
	[&"shimmer", "Shimmer"],
]

## The survival feature (group &"player_stats"): stats, rest_at_home(), rest_message.
var survival: Node
var sleep_button: Button
var close_button: Button
var result_label: Label
## Stat id -> [now Label, after Label].
var rows := {}


func _init() -> void:
	super(false)
	name = "BedPanel"
	visible = false
	custom_minimum_size.x = UiTokens.HOME_BED_PANEL_WIDTH
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(col)
	var title := Label.new()
	title.text = "Bed"
	title.theme_type_variation = &"HeadingLabel"
	col.add_child(title)
	var sub := Label.new()
	sub.text = "Sleep here to recover."
	sub.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	col.add_child(sub)

	var section := Label.new()
	section.text = "After sleeping"
	section.theme_type_variation = &"SectionLabel"
	col.add_child(section)
	var grid := GridContainer.new()
	grid.name = "Preview"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
	col.add_child(grid)
	for r: Array in ROWS:
		var name_label := Label.new()
		name_label.text = r[1]
		name_label.custom_minimum_size.x = UiTokens.HOME_BED_NAME_WIDTH
		name_label.add_theme_color_override("font_color", _colour(r[0]))
		grid.add_child(name_label)
		var now := Label.new()
		now.name = String(r[0]) + "Now"
		now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		now.custom_minimum_size.x = UiTokens.HOME_BED_VALUE_WIDTH
		grid.add_child(now)
		var arrow := Label.new()
		arrow.text = "→"
		arrow.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
		grid.add_child(arrow)
		var after := Label.new()
		after.name = String(r[0]) + "After"
		after.custom_minimum_size.x = UiTokens.HOME_BED_VALUE_WIDTH
		grid.add_child(after)
		rows[r[0]] = [now, after]
	var note := Label.new()
	note.name = "Note"
	note.text = "Food and water are not restored."
	note.theme_type_variation = &"DenseLabel"
	note.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	col.add_child(note)

	result_label = Label.new()
	result_label.name = "Result"
	result_label.add_theme_color_override("font_color", UiTokens.QUEST)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.visible = false
	col.add_child(result_label)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", UiTokens.SPACE_M)
	col.add_child(foot)
	close_button = Button.new()
	close_button.name = "CloseButton"
	close_button.text = "Close"
	close_button.theme_type_variation = &"SecondaryButton"
	close_button.custom_minimum_size = UiTokens.BUTTON_MIN
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	foot.add_child(close_button)
	sleep_button = Button.new()
	sleep_button.name = "SleepButton"
	sleep_button.text = "Sleep"
	sleep_button.custom_minimum_size = UiTokens.BUTTON_MIN
	sleep_button.focus_mode = Control.FOCUS_NONE
	sleep_button.pressed.connect(sleep)
	foot.add_child(sleep_button)


func open(p_survival: Node) -> void:
	survival = p_survival
	result_label.visible = false
	visible = true
	refresh()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Sleeps through the survival feature (its rule), then shows what happened.
func sleep() -> void:
	if survival == null or not survival.has_method(&"rest_at_home"):
		return
	survival.rest_at_home()
	var msg: Variant = survival.get(&"rest_message")
	result_label.text = String(msg) if msg is String and msg != "" else "You slept."
	result_label.visible = true
	refresh()


## Fills the now / after columns from the survival stats.
func refresh() -> void:
	var stats: PlayerStats = survival.get(&"stats") if survival != null else null
	sleep_button.disabled = stats == null
	if stats == null:
		for id in rows:
			rows[id][0].text = "-"
			rows[id][1].text = "-"
		return
	var after := stats.home_rest_preview()
	var now := {
		&"health": stats.health, &"mana": stats.mana,
		&"sprint": stats.sprint_reserve, &"shimmer": stats.shimmer,
	}
	var maxes := {
		&"health": stats.config.max_health, &"mana": stats.config.max_mana,
		&"sprint": stats.max_sprint_reserve(), &"shimmer": stats.max_shimmer(),
	}
	for id: StringName in rows:
		var mx: float = maxes[id]
		var a: float = after[String(id)]
		rows[id][0].text = _pair(now[id], mx)
		(rows[id][1] as Label).text = _pair(a, mx)
		var gain: bool = ceili(a - 0.0001) > ceili(float(now[id]) - 0.0001)
		(rows[id][1] as Label).add_theme_color_override("font_color", UiTokens.COMPARE_BETTER if gain else UiTokens.TEXT)
		(rows[id][1] as Label).tooltip_text = "" if gain else "No change"


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Rounded as the vitals show them (current up, maximum to nearest), so the two agree.
static func _pair(v: float, mx: float) -> String:
	return "%d / %d" % [ceili(v - 0.0001), roundi(mx)]


static func _colour(id: StringName) -> Color:
	match id:
		&"health":
			return UiTokens.HEALTH
		&"mana":
			return UiTokens.MANA
		&"sprint":
			return UiTokens.STAMINA
		&"shimmer":
			return UiTokens.SHIMMER
	return UiTokens.TEXT
