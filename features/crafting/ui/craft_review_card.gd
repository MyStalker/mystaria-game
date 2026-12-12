class_name CraftReviewCard
extends PanelContainer
## The quality review shown after every step (BLACKSMITHING_DESIGN.md section 4.6): speed and
## precision bars, score, grade, any input that limited it, the tools used, XP, a new record,
## the costs paid. Then Continue, or Stop here at a safe stopping point.

signal continue_pressed
signal stop_pressed
signal close_pressed

var _box: VBoxContainer


func _init() -> void:
	add_theme_stylebox_override("panel", CraftUi.panel_style(Color(0.11, 0.105, 0.135, 0.99), 18))
	custom_minimum_size = Vector2(520, 0)
	_box = CraftUi.vbox(7)
	add_child(_box)


## Fills the card. `run_over` is true when no step follows (finished item, F, or last step).
func show_review(review: CraftStepReview, rules: CraftRules, run_over: bool) -> void:
	CraftUi.clear(_box)
	var grades := rules.grades
	var head := CraftUi.hbox(12)
	_box.add_child(head)
	head.add_child(CraftUi.grade_badge(grades, review.grade, 54))
	var titles := CraftUi.vbox(0)
	head.add_child(titles)
	var how := {&"manual": "", &"repeat": " (repeated from a record)", &"transmute": " (transmuted)", &"automatic": ""}
	titles.add_child(CraftUi.label("%s: grade %s%s" % [review.step_name, CraftGrade.letter(review.grade), how.get(review.how, "")], 22))
	titles.add_child(CraftUi.label(_headline(review), 14, CraftUi.WARN if not review.passed() else CraftUi.MUTED, true))
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if review.how == &"manual" and review.fail_reason == &"":
		_box.add_child(_bar("Speed", review.speed_score))
		_box.add_child(_bar("Precision", review.precision_score))
		_box.add_child(CraftUi.label("Score %d of 100. S from %d, A from %d, B from %d, C from %d." % [
			roundi(review.score), roundi(grades.grade_s_from), roundi(grades.grade_a_from), roundi(grades.grade_b_from), roundi(grades.grade_c_from)], 13, CraftUi.MUTED))
	if review.limited_by_inputs:
		_box.add_child(CraftUi.label("The work itself earned %s, but a step cannot beat its inputs. %s" % [
			CraftGrade.letter(review.earned_grade), review.cap_reason], 14, CraftUi.WARN, true))
	for note in review.notes:
		_box.add_child(CraftUi.label(note, 13, CraftUi.MUTED, true))

	if not review.outputs.is_empty():
		var made := PackedStringArray()
		for o in review.outputs:
			made.append("%d %s" % [o.qty, CraftItems.label(o.item_id, o.grade)])
		var text := "Made: " + ", ".join(made) + "."
		if review.stored_on_rack > 0:
			text += " No room in the pack: %d left on the workshop rack." % review.stored_on_rack
		_box.add_child(CraftUi.label(text, 15, CraftUi.GOOD, true))
	elif review.passed():
		_box.add_child(CraftUi.label("The result cannot be stored. The next step follows straight away.", 14, CraftUi.MUTED, true))
	if not review.scrap.is_empty():
		_box.add_child(CraftUi.label("Recovered %d %s." % [review.scrap.qty, CraftItems.base_name(review.scrap.item_id)], 14, CraftUi.MUTED))
	elif not review.passed() and review.returned.is_empty():
		_box.add_child(CraftUi.label("Nothing could be recovered.", 14, CraftUi.MUTED))
	for back: Dictionary in review.returned:
		_box.add_child(CraftUi.label("Kept %d %s." % [back.qty, CraftItems.base_name(back.item_id).to_lower()], 14, CraftUi.MUTED))

	if review.xp_gained > 0:
		_box.add_child(CraftUi.label("+%d blacksmithing XP (level %d)." % [review.xp_gained, review.level_after], 15, CraftUi.GOOD))
	elif review.how == &"manual" and review.passed():
		_box.add_child(CraftUi.label("No XP: this grade was already reached for this step.", 13, CraftUi.MUTED))
	if review.new_record:
		_box.add_child(CraftUi.label("New record stored. This step can now be repeated instantly at grade %s." % CraftGrade.letter(review.grade), 14, CraftUi.GOOD, true))

	if not review.implements_used.is_empty():
		_box.add_child(CraftUi.label("Used: " + ", ".join(review.implements_used) + ".", 13, CraftUi.MUTED, true))
	_box.add_child(CraftUi.label("Cost: " + _costs(review) + ".", 13, CraftUi.MUTED, true))

	var buttons := CraftUi.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(buttons)
	if run_over:
		buttons.add_child(CraftUi.button("Done", func() -> void: close_pressed.emit(), Vector2(140, 40)))
	else:
		if review.safe_stop:
			buttons.add_child(CraftUi.button("Stop here", func() -> void: stop_pressed.emit(), Vector2(120, 40),
				"Keep what has been made so far and finish another time."))
		buttons.add_child(CraftUi.button("Continue", func() -> void: continue_pressed.emit(), Vector2(140, 40)))


func _headline(review: CraftStepReview) -> String:
	if not review.passed():
		var why := review.fail_text if review.fail_text != "" else "The work was too rough to use."
		return why + " An F stops the craft."
	if review.finished_item:
		return "The item is finished."
	match review.how:
		&"repeat": return "The record's grade and costs were reproduced. Repeats pay no XP."
		&"transmute": return "Perfect speed and accuracy, paid for in mana. No XP."
		&"automatic": return "No play needed. It takes the grade of what went into it."
	return "Quality review"


func _bar(text: String, share: float) -> Control:
	var row := CraftUi.hbox(10)
	var l := CraftUi.label(text, 14)
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = share * 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(300, 16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(CraftUi.label("%d%%" % roundi(share * 100.0), 14))
	return row


func _costs(review: CraftStepReview) -> String:
	var parts := PackedStringArray()
	if review.work_units > 0.0:
		parts.append("%s work units (food and water)" % CraftUi.num(review.work_units))
	if review.stamina > 0.0:
		parts.append("%s working stamina" % CraftUi.num(review.stamina))
	if review.mana > 0.0:
		parts.append("%s mana" % CraftUi.num(review.mana))
	if not review.consumables.is_empty():
		parts.append("extra " + CraftUi.item_list(review.consumables))
	if review.seconds > 0.0 and review.how != &"transmute":
		parts.append("%s seconds" % CraftUi.num(snappedf(review.seconds, 0.1)))
	return ", ".join(parts) if not parts.is_empty() else "nothing"
