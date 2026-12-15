class_name CraftReviewCard
extends PanelContainer
## The quality review shown after every step (BLACKSMITHING_DESIGN.md section 4.6; S09 shared
## chrome on the B10 card, native 1080p): speed and precision bars, score, grade (letter and
## colour; F with a cross), any input that limited it, the tools used, XP, a new record, the
## costs paid. Then Continue (B07), or Stop here (B08) at a safe stopping point.

signal continue_pressed
signal stop_pressed
signal close_pressed

var _box: VBoxContainer


func _init() -> void:
	theme_type_variation = "CraftCard"
	custom_minimum_size = Vector2(UiTokens.CRAFT_CARD_WIDTH, 0)
	_box = CraftSkin.vbox(UiTokens.SPACE_S)
	add_child(_box)


## Fills the card. `run_over` is true when no step follows (finished item, F, or last step).
func show_review(review: CraftStepReview, rules: CraftRules, run_over: bool) -> void:
	CraftSkin.clear(_box)
	var grades := rules.grades
	var head := CraftSkin.hbox(UiTokens.SPACE_L)
	_box.add_child(head)
	head.add_child(CraftSkin.grade_badge(review.grade, 72))
	var titles := CraftSkin.vbox(UiTokens.SPACE_XS)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(titles)
	var how := {&"manual": "", &"repeat": " (repeated from a record)", &"transmute": " (transmuted)", &"automatic": ""}
	titles.add_child(CraftSkin.label("%s: grade %s%s" % [review.step_name, CraftGrade.letter(review.grade), how.get(review.how, "")], "HeadingLabel", true))
	titles.add_child(CraftSkin.label(_headline(review), "CraftWarn" if not review.passed() else "CraftDim", true))
	_box.add_child(CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA))

	if review.how == &"manual" and review.fail_reason == &"":
		_box.add_child(_bar("Speed", review.speed_score))
		_box.add_child(_bar("Precision", review.precision_score))
		_box.add_child(CraftSkin.label("Score %d of 100. S from %d, A from %d, B from %d, C from %d." % [
			roundi(review.score), roundi(grades.grade_s_from), roundi(grades.grade_a_from), roundi(grades.grade_b_from), roundi(grades.grade_c_from)], "CraftDim"))
	if review.limited_by_inputs:
		_box.add_child(CraftSkin.label("The work itself earned %s, but a step cannot beat its inputs. %s" % [
			CraftGrade.letter(review.earned_grade), review.cap_reason], "CraftWarn", true))
	for note in review.notes:
		_box.add_child(CraftSkin.label(note, "CraftDim", true))

	if not review.outputs.is_empty():
		var made := PackedStringArray()
		for o in review.outputs:
			made.append("%d %s" % [o.qty, CraftItems.label(o.item_id, o.grade)])
		var text := "Made: " + ", ".join(made) + "."
		if review.stored_on_rack > 0:
			text += " No room in the pack: %d left on the workshop rack." % review.stored_on_rack
		_box.add_child(CraftSkin.label(text, "CraftGood", true))
	elif review.passed():
		_box.add_child(CraftSkin.label("The result cannot be stored. The next step follows straight away.", "CraftDim", true))
	if not review.scrap.is_empty():
		_box.add_child(CraftSkin.label("Recovered %d %s." % [review.scrap.qty, CraftItems.base_name(review.scrap.item_id)], "CraftDim"))
	elif not review.passed() and review.returned.is_empty():
		_box.add_child(CraftSkin.label("Nothing could be recovered.", "CraftDim"))
	for back: Dictionary in review.returned:
		_box.add_child(CraftSkin.label("Kept %d %s." % [back.qty, CraftItems.base_name(back.item_id).to_lower()], "CraftDim"))

	if review.xp_gained > 0:
		_box.add_child(CraftSkin.label("+%d blacksmithing XP (level %d)." % [review.xp_gained, review.level_after], "CraftAccent"))
	elif review.how == &"manual" and review.passed():
		_box.add_child(CraftSkin.label("No XP: this grade was already reached for this step.", "CraftDim"))
	if review.new_record:
		_box.add_child(CraftSkin.label("New record stored. This step can now be repeated instantly at grade %s." % CraftGrade.letter(review.grade), "CraftAccent", true))

	if not review.implements_used.is_empty():
		_box.add_child(CraftSkin.label("Used: " + ", ".join(review.implements_used) + ".", "CraftDim", true))
	_box.add_child(CraftSkin.label("Cost: " + _costs(review) + ".", "CraftDim", true))

	var buttons := CraftSkin.hbox(UiTokens.SPACE_M)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(buttons)
	if run_over:
		buttons.add_child(CraftSkin.button("Done", func() -> void: close_pressed.emit(), "CraftPrimaryButton", Vector2(180, UiTokens.CRAFT_CONTROL_HEIGHT)))
	else:
		if review.safe_stop:
			buttons.add_child(CraftSkin.button("Stop here", func() -> void: stop_pressed.emit(), "CraftSecondaryButton", Vector2(180, UiTokens.CRAFT_CONTROL_HEIGHT),
				"Stop here\nKeep what has been made so far and finish another time."))
		buttons.add_child(CraftSkin.button("Continue", func() -> void: continue_pressed.emit(), "CraftPrimaryButton", Vector2(180, UiTokens.CRAFT_CONTROL_HEIGHT)))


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
	var row := CraftSkin.hbox(UiTokens.SPACE_M)
	var l := CraftSkin.label(text, "CraftBody")
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	# A neutral gold fill (no resource meaning): the shared painted bar.
	var bar := UiResourceBar.new()
	bar.kind = &"xp_combat"
	bar.max_value = 100.0
	bar.value = share * 100.0
	bar.value_text = "%d%%" % roundi(share * 100.0)
	bar.custom_minimum_size = Vector2(0, UiTokens.CRAFT_BAR_SIZE.y)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	return row


func _costs(review: CraftStepReview) -> String:
	var parts := PackedStringArray()
	if review.work_units > 0.0:
		parts.append("%s work units (food and water)" % CraftSkin.num(review.work_units))
	if review.stamina > 0.0:
		parts.append("%s working stamina" % CraftSkin.num(review.stamina))
	if review.mana > 0.0:
		parts.append("%s mana" % CraftSkin.num(review.mana))
	if not review.consumables.is_empty():
		parts.append("extra " + CraftSkin.item_list(review.consumables))
	if review.seconds > 0.0 and review.how != &"transmute":
		parts.append("%s seconds" % CraftSkin.num(snappedf(review.seconds, 0.1)))
	return ", ".join(parts) if not parts.is_empty() else "nothing"
