class_name AtticForgeOverlay
extends Control
## What the attic shows over the painted room while Rascal is smithing (Stalker, 2026-12-15),
## presentation only (AtticScreen decides; this draws and reports presses):
##
##   step strip     across the top: every step of the recipe (CraftStepBar), each chip taking
##                  its grade colour and letter as it is done
##   selector arrow the approved B11 triangle, turned down and bobbing over the station to click
##   step card      bottom right: which step, what to click, the best grade still possible, and
##                  the other ways through a step the crafting screen offers (repeat a record,
##                  transmute, use the best materials, stop here / give up)
##   finished card  in the middle when the run ends: what was made (or where it failed), with
##                  Continue crafting and Exit
##   message line   a short note (a step's grade, a refusal) that fades after a few seconds
##
## Uses the crafting skin (CraftSkin) so the cards match the Blacksmithing screen.

signal repeat_pressed
signal transmute_pressed
signal stop_pressed
signal give_up_pressed
signal best_inputs_toggled(on: bool)
signal continue_pressed
signal exit_pressed

var strip: CraftStepBar
var arrow: AtticSelectorArrow
var step_card: PanelContainer
var finished_card: PanelContainer
var message: Label
var continue_button: Button
var exit_button: Button

var _strip_band: ColorRect
var _step_box: VBoxContainer
var _finished_box: VBoxContainer
var _message_time := 0.0


func _init() -> void:
	name = "Forge"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	CraftSkin.apply(self)
	_strip_band = ColorRect.new()
	_strip_band.color = UiTokens.ATTIC_STRIP_SHADE
	_strip_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip_band.anchor_right = 1.0
	add_child(_strip_band)
	strip = CraftStepBar.new()
	strip.name = "StepStrip"
	strip.anchor_right = 1.0
	strip.offset_left = UiTokens.CRAFT_PAGE_MARGIN
	strip.offset_right = -UiTokens.CRAFT_PAGE_MARGIN
	strip.offset_top = UiTokens.SPACE_S
	strip.guide_button.visible = false
	add_child(strip)

	arrow = AtticSelectorArrow.new()
	add_child(arrow)

	step_card = PanelContainer.new()
	step_card.name = "StepCard"
	step_card.theme_type_variation = "CraftCard"
	step_card.custom_minimum_size.x = UiTokens.ATTIC_STEP_PANEL_WIDTH
	# Bottom middle, over the rug and the trapdoor: nothing there responds while smithing, and
	# the vitals keep the bottom-left corner.
	step_card.anchor_left = 0.5
	step_card.anchor_right = 0.5
	step_card.anchor_top = 1.0
	step_card.anchor_bottom = 1.0
	step_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	step_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	step_card.offset_bottom = -UiTokens.SPACE_L
	_step_box = CraftSkin.vbox(UiTokens.SPACE_S)
	step_card.add_child(_step_box)
	add_child(step_card)

	finished_card = PanelContainer.new()
	finished_card.name = "FinishedCard"
	finished_card.theme_type_variation = "CraftCard"
	finished_card.custom_minimum_size.x = UiTokens.ATTIC_FINISHED_WIDTH
	finished_card.set_anchors_preset(Control.PRESET_CENTER)
	finished_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	finished_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_finished_box = CraftSkin.vbox(UiTokens.SPACE_M)
	finished_card.add_child(_finished_box)
	add_child(finished_card)

	message = Label.new()
	message.name = "Message"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_outline_color", UiTokens.INTERIOR_CAPTION_OUTLINE)
	message.add_theme_constant_override("outline_size", UiTokens.INTERIOR_HINT_OUTLINE_SIZE)
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.anchor_right = 1.0
	message.anchor_top = 1.0
	message.anchor_bottom = 1.0
	message.offset_top = -UiTokens.CRAFT_FOOTER_HEIGHT - UiTokens.SPACE_XXL
	message.offset_bottom = -UiTokens.CRAFT_FOOTER_HEIGHT
	add_child(message)
	step_card.resized.connect(_place_message)
	hide_all()


func _ready() -> void:
	strip.resized.connect(_fit_band)
	_fit_band()


func _fit_band() -> void:
	_strip_band.offset_bottom = strip_bottom()


## Where the step strip's shade band ends (logical px): the room's caption sits under it.
func strip_bottom() -> float:
	return UiTokens.SPACE_S * 2.0 + maxf(strip.size.y, strip.get_combined_minimum_size().y)


## The message line sits just above the step card while it shows, else near the bottom.
func _place_message() -> void:
	var bottom := -UiTokens.CRAFT_FOOTER_HEIGHT
	if step_card.visible:
		bottom = -(step_card.size.y + UiTokens.SPACE_L + UiTokens.SPACE_S)
	message.offset_bottom = bottom
	message.offset_top = bottom - UiTokens.SPACE_XXL


func hide_all() -> void:
	_strip_band.visible = false
	strip.visible = false
	arrow.visible = false
	step_card.visible = false
	finished_card.visible = false
	_place_message()


## True while the finished card waits for a choice.
func finished_showing() -> bool:
	return finished_card.visible


# --- Working: strip, arrow, step card ---------------------------------------------------------

## Binds the strip to a run (a new run, or the same one after a step).
func show_strip(run: CraftRun, grades: CraftGradesConfig) -> void:
	if strip.run != run:
		strip.bind(run, grades)
	else:
		strip.refresh()
	strip.visible = true
	_strip_band.visible = true
	_fit_band.call_deferred()


## The step card for the current step of `run`: `station` names what to click.
func show_step(run: CraftRun, station: String, session: CraftSession) -> void:
	finished_card.visible = false
	CraftSkin.clear(_step_box)
	var e := run.current()
	if e == null:
		step_card.visible = false
		return
	step_card.visible = true
	_place_message.call_deferred()
	var n := run.entries.find(e) + 1
	_step_box.add_child(CraftSkin.label("Step %d of %d: %s" % [n, run.entries.size(), e.step.display_name], "HeadingLabel"))
	var how := "Click the %s." % station.to_lower()
	if e.step.automatic:
		how = "Click the %s to fit it together." % station.to_lower()
	_step_box.add_child(CraftSkin.label(how, "CraftBody", true))
	var best := run.best_possible(run.index)
	var best_row := CraftSkin.hbox(UiTokens.SPACE_S)
	_step_box.add_child(best_row)
	best_row.add_child(CraftSkin.label("Best possible:", "CraftDim"))
	best_row.add_child(CraftSkin.grade_badge(best.grade, UiTokens.CRAFT_GRADE_BADGE))
	var why := CraftSkin.label(best.reason if best.reason != "" else "Nothing limits this step.", "CraftDim", true)
	why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best_row.add_child(why)
	if run.has_input_choice():
		var best_inputs := CheckBox.new()
		best_inputs.name = "BestInputs"
		best_inputs.text = "Use my best materials"
		best_inputs.tooltip_text = "By default a step uses the lowest grade you hold, so better stock is kept. Tick this to use the best instead: the step can then reach a higher grade."
		best_inputs.focus_mode = Control.FOCUS_NONE
		best_inputs.button_pressed = run.use_best_inputs
		best_inputs.toggled.connect(func(on: bool) -> void: best_inputs_toggled.emit(on))
		_step_box.add_child(best_inputs)
	if not e.step.automatic:
		var manual := run.manual_option()
		if not manual.ok:
			_step_box.add_child(CraftSkin.label(manual.reason, "CraftWarn", true))
	else:
		var auto := run.automatic_option()
		if not auto.ok:
			_step_box.add_child(CraftSkin.label(auto.reason, "CraftWarn", true))
	var row := CraftSkin.hbox(UiTokens.SPACE_S)
	var btn := Vector2(0, UiTokens.CRAFT_CONTROL_HEIGHT)
	if not e.step.automatic:
		var record := run.best_usable_record()
		if record != null:
			var check := run.repeat_check(record)
			var b := CraftSkin.button("Repeat record (%s)" % CraftGrade.letter(record.grade), func() -> void: repeat_pressed.emit(),
				"CraftSecondaryButton", btn, "Repeat a record\nInstant, no XP: " + CraftLedgerPages.costs(record) + ("" if check.ok else "\n" + String(check.reason)))
			b.name = "RepeatButton"
			b.disabled = not check.ok
			row.add_child(b)
		var transmute := run.transmute_option()
		if transmute.visible:
			var t := CraftSkin.button("Transmute (%s mana)" % CraftSkin.num(transmute.mana), func() -> void: transmute_pressed.emit(),
				"CraftSecondaryButton", btn, "Transmute\nPerfect speed and accuracy for this step, for real mana. Pays no XP." + ("" if transmute.ok else "\n" + String(transmute.reason)))
			t.name = "TransmuteButton"
			t.disabled = not transmute.ok
			row.add_child(t)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	if run.can_stop():
		var stop := CraftSkin.button("Stop here (Esc)", func() -> void: stop_pressed.emit(), "CraftSecondaryButton", btn,
			"Stop here\nKeep what has been made so far and choose again.")
		stop.name = "StopButton"
		row.add_child(stop)
	elif run.carry_active:
		var give := CraftSkin.button("Give up (the melt is lost)", func() -> void: give_up_pressed.emit(), "CraftSecondaryButton", btn,
			"Give up\nMolten metal cannot be stored. Giving up is an F: half the metal comes back as scrap.")
		give.name = "GiveUpButton"
		row.add_child(give)
	_step_box.add_child(row)


## Puts the arrow's tip at `tip` (this overlay's local px).
func point_at(tip: Vector2) -> void:
	arrow.visible = true
	arrow.tip = tip


# --- Finished --------------------------------------------------------------------------------

## The run is over: what came of it, with Continue crafting and Exit.
func show_finished(run: CraftRun, last: CraftStepReview) -> void:
	step_card.visible = false
	arrow.visible = false
	_place_message()
	CraftSkin.clear(_finished_box)
	finished_card.visible = true
	var head := CraftSkin.hbox(UiTokens.SPACE_L)
	_finished_box.add_child(head)
	if run.outcome == &"completed":
		head.add_child(CraftSkin.item_icon(run.result_item, UiTokens.ATTIC_FINISHED_ICON))
		var col := CraftSkin.vbox(UiTokens.SPACE_XS)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(col)
		col.add_child(CraftSkin.label("Made: %s" % CraftItems.label(run.result_item, run.result_grade), "HeadingLabel", true))
		var where := "Added to your pack."
		if last != null and last.stored_on_rack > 0:
			where = "Your pack was full: it is waiting in storage."
		col.add_child(CraftSkin.label(where, "CraftGood", true))
		if run.batch_total > 1:
			var made := 1 + run.batch_made
			var batch := "Made %d of %d: the first by hand, the rest from its records." % [made, run.batch_total]
			if made < run.batch_total:
				batch = "Made %d of %d: the first by hand. The rest stopped: %s" % [made, run.batch_total, run.batch_error]
			col.add_child(CraftSkin.label(batch, "CraftGood" if made == run.batch_total else "CraftWarn", true))
		head.add_child(CraftSkin.grade_badge(run.result_grade, 64))
	else:
		var failed_at := last.step_name if last != null else "a step"
		head.add_child(CraftSkin.grade_badge(CraftGrade.F, 64))
		var col := CraftSkin.vbox(UiTokens.SPACE_XS)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(col)
		col.add_child(CraftSkin.label("The craft failed at %s." % failed_at.to_lower(), "HeadingLabel", true))
		if last != null and last.fail_text != "":
			col.add_child(CraftSkin.label(last.fail_text, "CraftWarn", true))
		if last != null and not last.scrap.is_empty():
			col.add_child(CraftSkin.label("Scrap: %d %s." % [last.scrap.qty, CraftItems.label(last.scrap.item_id)], "CraftDim", true))
	var xp := 0
	for r in run.reviews:
		xp += r.xp_gained
	if xp > 0:
		_finished_box.add_child(CraftSkin.label("+%d blacksmithing XP." % xp, "CraftDim"))
	var row := CraftSkin.hbox(UiTokens.SPACE_M)
	row.alignment = BoxContainer.ALIGNMENT_END
	_finished_box.add_child(row)
	exit_button = CraftSkin.button("Exit (Esc)", func() -> void: exit_pressed.emit(), "CraftSecondaryButton",
		Vector2(200, UiTokens.CRAFT_CONTROL_HEIGHT), "Exit\nBack to the room.")
	exit_button.name = "ExitButton"
	row.add_child(exit_button)
	continue_button = CraftSkin.button("Continue crafting", func() -> void: continue_pressed.emit(), "CraftPrimaryButton",
		Vector2(260, UiTokens.CRAFT_CONTROL_HEIGHT), "Continue crafting\nBack to the Blacksmithing menu.")
	continue_button.name = "ContinueButton"
	row.add_child(continue_button)


# --- Message line -----------------------------------------------------------------------------

func say(text: String, warn: bool = false) -> void:
	message.text = text
	message.add_theme_color_override("font_color", UiTokens.WARNING if warn else UiTokens.TEXT)
	message.modulate.a = 1.0
	_message_time = UiTokens.ATTIC_MESSAGE_SECONDS


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time = maxf(0.0, _message_time - delta)
		message.modulate.a = clampf(_message_time / 0.6, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	# The finished card holds the room: Esc is Exit, Enter is Continue crafting.
	if not finished_card.visible or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		exit_pressed.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		continue_pressed.emit()
		get_viewport().set_input_as_handled()
