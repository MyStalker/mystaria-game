class_name CraftStandInMinigame
extends CraftMinigame
## The stand-in minigame: two sliders that set the speed and precision scores directly, so every
## crafting rule can be tried before the real minigames exist. It is also the smallest complete
## example of the minigame contract (features/crafting/MINIGAME_INTERFACE.md).

## 0 to 1. Scripted players and tests set these and call submit().
var speed_value: float = 1.0
var precision_value: float = 1.0
## Working stamina to spend when submitting (to try the pool, mana overdraft and records).
var stamina_to_spend: float = 0.0
## Extra items to use up when submitting: item id -> quantity (to try consumables in records).
var extra_items: Dictionary = {}

var _speed_slider: HSlider
var _precision_slider: HSlider
var _stamina_slider: HSlider
var _preview: Label
var _message: Label


func _start() -> void:
	_build()
	_refresh()


func _tick(_dt: float) -> void:
	# Nothing runs on the clock here; a real minigame advances its simulation with dt.
	pass


func _guide_lines() -> Array[String]:
	return ["Stand-in step: set the two sliders and press Finish step.",
		"Speed and precision each count for half of the score."]


## Ends the step with the chosen scores. False if the stamina cannot be paid yet.
func submit() -> bool:
	if not accepting_input():
		return false
	if stamina_to_spend > 0.0 and not spend_stamina(stamina_to_spend):
		if _message != null:
			_message.text = "Not enough stamina or mana for that. Lower it, or wait for the pool to refill."
		return false
	for item_id: StringName in extra_items:
		use_consumable(item_id, extra_items[item_id])
	play_sound(&"craft_standin_done")
	complete(precision_value, speed_value)
	return true


## Ends the step as a failure (to try F and scrap).
func submit_failure() -> void:
	if accepting_input():
		fail(&"stand_in_failure", "The stand-in step was failed on purpose.")


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.11, 0.14, 0.96)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "%s: stand-in step" % context.step.display_name
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var blurb := Label.new()
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.text = "The real %s minigame is not plugged in yet. Set the scores it would have reported." % String(context.operation)
	blurb.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
	box.add_child(blurb)

	_speed_slider = _add_slider(box, "Speed", 1.0, 100.0, speed_value * 100.0)
	_precision_slider = _add_slider(box, "Precision", 0.0, 100.0, precision_value * 100.0)
	_stamina_slider = _add_slider(box, "Stamina to spend", 0.0, 80.0, stamina_to_spend)
	_preview = Label.new()
	_preview.add_theme_font_size_override("font_size", 18)
	box.add_child(_preview)

	var tools := Label.new()
	tools.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tools.add_theme_font_size_override("font_size", 13)
	tools.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	var lines := PackedStringArray(["What a real minigame would be handed (grade changes difficulty, never the best score):"])
	for role: StringName in context.implements:
		var imp: CraftImplement = context.implements[role]
		lines.append("  %s: %s, power %.2f, precision %.2f, sway %.0f%%" % [String(role), imp.describe(), imp.power, imp.precision, imp.sway * 100.0])
	tools.text = "\n".join(lines)
	box.add_child(tools)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var done := Button.new()
	done.text = "Finish step"
	done.custom_minimum_size = Vector2(160, 40)
	done.pressed.connect(submit)
	row.add_child(done)
	var bad := Button.new()
	bad.text = "Fail the step (F)"
	bad.custom_minimum_size = Vector2(160, 40)
	bad.pressed.connect(submit_failure)
	row.add_child(bad)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_color_override("font_color", Color(1, 0.75, 0.55))
	box.add_child(_message)


func _add_slider(box: VBoxContainer, text: String, low: float, high: float, value: float) -> HSlider:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(150, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 1.0
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(func(_v: float) -> void: _refresh())
	row.add_child(slider)
	return slider


func _refresh() -> void:
	if _speed_slider == null:
		return
	speed_value = _speed_slider.value / 100.0
	precision_value = _precision_slider.value / 100.0
	stamina_to_spend = _stamina_slider.value
	var grades := context.rules.grades
	var score := grades.score(speed_value, precision_value)
	var grade := grades.grade_for_score(score)
	var text := "Speed %d%%, precision %d%%: score %d, grade %s" % [roundi(speed_value * 100.0), roundi(precision_value * 100.0), roundi(score), CraftGrade.letter(grade)]
	if grade >= CraftGrade.C and context.input_cap < grade:
		text += " (inputs limit it to %s)" % CraftGrade.letter(context.input_cap)
	_preview.text = text
	_preview.add_theme_color_override("font_color", grades.colour(grade).lightened(0.25))
