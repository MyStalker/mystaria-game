class_name CraftStepBar
extends PanelContainer
## The step bar across the top of the crafting screen during a run (BLACKSMITHING_DESIGN.md
## section 4.6; S09 shared chrome, native 1080p): the item's name, one chip per step of the chain
## in order with a connector between them, and the Guide button (B08 secondary; the Guide pauses
## the minigame clock). The chain can be any length: the chips scroll sideways when they do not
## fit.

signal guide_pressed

var run: CraftRun
var grades: CraftGradesConfig

var _row: HBoxContainer
var _title: Label
var _chips: Array[CraftStepChip] = []
## The Guide button (the attic's step strip hides it: there is no minigame to pause there).
var guide_button: Button


func _init() -> void:
	custom_minimum_size.y = UiTokens.CRAFT_STEP_BAR_HEIGHT
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var outer := CraftSkin.hbox(UiTokens.SPACE_L)
	add_child(outer)
	# The item name on the A02 parchment brushstroke, as on the page header.
	var banner := Control.new()
	banner.custom_minimum_size = Vector2(300, 72)
	banner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stroke := TextureRect.new()
	stroke.texture = UiTheme.tex(UiTokens.CRAFT_TITLE_BANNER)
	stroke.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stroke.stretch_mode = TextureRect.STRETCH_SCALE
	stroke.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(stroke)
	_title = CraftSkin.label("", "CraftTitleInk")
	_title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.offset_left = UiTokens.SPACE_XL
	_title.offset_right = -UiTokens.SPACE_XL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.add_child(_title)
	outer.add_child(banner)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	_row = CraftSkin.hbox(0)
	center.add_child(_row)
	var guide := CraftSkin.button("Guide", func() -> void: guide_pressed.emit(), "CraftSecondaryButton",
		Vector2(150, UiTokens.CRAFT_CONTROL_HEIGHT), "Guide\nOpen the recipe card. Pauses the minigame.")
	guide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	outer.add_child(guide)
	guide_button = guide


func bind(p_run: CraftRun, p_grades: CraftGradesConfig) -> void:
	run = p_run
	grades = p_grades
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_chips.clear()
	_title.text = run.recipe.display_name
	for i in run.entries.size():
		if i > 0:
			_row.add_child(Arrow.new())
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
			"colour": chip.fill_colour(), "current": chip.current, "pip": chip.pip_grade, "tooltip": chip.tooltip_text,
			"cross": chip.has_cross()})
	return out


## The connector between two chips: the B11 triangle turned to point onward.
class Arrow extends TextureRect:
	func _init() -> void:
		texture = CraftSkin.disclosure_texture(false, UiTokens.CRAFT_DISCLOSURE_WIDTH)
		stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		custom_minimum_size = Vector2(UiTokens.SPACE_XL, UiTokens.CRAFT_STEP_CHIP.y)
		modulate = Color(1, 1, 1, 0.7)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
