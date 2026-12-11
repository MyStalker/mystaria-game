class_name CraftStepBar
extends PanelContainer
## The step bar across the top of the screen (BLACKSMITHING_DESIGN.md section 4.6): one chip
## per step of the chain, in order, and the Guide button.

signal guide_pressed

var run: CraftRun
var grades: CraftGradesConfig

var _row: HBoxContainer
var _title: Label
var _chips: Array[CraftStepChip] = []


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.085, 0.11, 0.97)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.custom_minimum_size = Vector2(170, 0)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	outer.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(_row)
	var guide := Button.new()
	guide.text = "Guide"
	guide.tooltip_text = "Open the recipe card. Pauses the minigame."
	guide.custom_minimum_size = Vector2(84, 40)
	guide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	guide.focus_mode = Control.FOCUS_NONE
	guide.pressed.connect(func() -> void: guide_pressed.emit())
	outer.add_child(guide)


func bind(p_run: CraftRun, p_grades: CraftGradesConfig) -> void:
	run = p_run
	grades = p_grades
	for child in _row.get_children():
		child.queue_free()
	_chips.clear()
	_title.text = run.recipe.display_name
	for i in run.entries.size():
		if i > 0:
			var arrow := Label.new()
			arrow.text = ">"
			arrow.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
			_row.add_child(arrow)
		var chip := CraftStepChip.new()
		chip.grades = grades
		_row.add_child(chip)
		_chips.append(chip)
	refresh()


## Brings every chip up to date with the run.
func refresh() -> void:
	if run == null:
		return
	for i in _chips.size():
		var e := run.entries[i]
		var chip := _chips[i]
		chip.title = e.step.display_name
		chip.operation = e.step.operation
		chip.status = e.status
		chip.grade = e.grade
		chip.current = i == run.index
		chip.pip_grade = CraftGrade.NONE
		chip.tooltip_text = ""
		if e.status == CraftChainEntry.Status.PENDING or e.status == CraftChainEntry.Status.ACTIVE:
			var best := run.best_possible(i) if run.index >= 0 else {"grade": CraftGrade.NONE, "reason": ""}
			chip.pip_grade = best.grade
			chip.tooltip_text = "Best possible: %s. %s" % [CraftGrade.letter(best.grade), best.reason if best.reason != "" else "Nothing limits this step."]
		elif e.status == CraftChainEntry.Status.HELD:
			chip.tooltip_text = "Already made: Rascal holds the grade %s result." % CraftGrade.letter(e.grade)
		elif e.status == CraftChainEntry.Status.DONE:
			chip.tooltip_text = "Done: grade %s." % CraftGrade.letter(e.grade)
		elif e.status == CraftChainEntry.Status.FAILED:
			chip.tooltip_text = "Failed. The craft stopped here."
		chip.queue_redraw()


## What the bar shows, for tests: [{name, status, letter, colour, current, pip}].
func chip_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for chip in _chips:
		out.append({"name": chip.title, "status": chip.status, "letter": chip.letter(),
			"colour": chip.fill_colour(), "current": chip.current, "pip": chip.pip_grade, "tooltip": chip.tooltip_text})
	return out
