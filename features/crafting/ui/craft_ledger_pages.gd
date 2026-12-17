class_name CraftLedgerPages
extends RefCounted
## The two other navigation pages of the crafting screen (S08):
##   Unfinished Projects: workpieces put down part-way, as they really stand (D09 row placeholder
##     on the B02 strip), each with Resume.
##   Records: recorded mastery per recipe and step: best grade by hand, every stored record with
##     its costs, transmute records, and Pin.
## Built fresh each time the page opens; callbacks go back to the screen.


## Unfinished Projects. `on_resume(workpiece_id)`.
static func projects(session: CraftSession, on_resume: Callable) -> Control:
	var col := CraftSkin.vbox(UiTokens.SPACE_M)
	col.add_child(CraftSkin.label("Unfinished projects", "HeadingLabel"))
	col.add_child(CraftSkin.label("Steps put down part-way keep their own progress and can be picked up again, in any order. Their materials were used when they were started.", "CraftDim", true))
	if session.workshop == null or session.workshop.workpieces.is_empty():
		col.add_child(CraftSkin.label("Nothing is waiting. Steps that can be put down (carving, pressing) offer it while you work.", "CraftBody", true))
		return CraftScrollBar.wrap(col)
	for w in session.workshop.workpieces:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", CraftSkin.box(UiTokens.CRAFT_STONE_BAR, UiTokens.CRAFT_ROW_HEIGHT + 16, [26, 16, 26, 16],
			[UiTokens.SPACE_L, UiTokens.SPACE_S, UiTokens.SPACE_L, UiTokens.SPACE_S]))
		col.add_child(row)
		var line := CraftSkin.hbox(UiTokens.SPACE_L)
		row.add_child(line)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(UiTokens.CRAFT_NODE_ICON, UiTokens.CRAFT_NODE_ICON)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var op := w.operation
		icon.draw.connect(func() -> void:
			icon.draw_circle(icon.size * 0.5, icon.size.x * 0.5, Color(UiTokens.NIGHT, 0.95))
			# The painted ledger ring (09 workshop UI) over the icon; the drawn ring without it.
			var ring := CraftSharedArt.square("crafting_ledger_ring", icon.size.x + 6.0)
			CraftSkin.draw_operation(icon, icon.size * 0.5, icon.size.x * 0.3, op, UiTokens.IVORY)
			if ring != null:
				icon.draw_texture_rect(ring, Rect2(Vector2(-3, -3), icon.size + Vector2(6, 6)), false)
			else:
				icon.draw_arc(icon.size * 0.5, icon.size.x * 0.5, 0, TAU, 32, UiTokens.NOURISHMENT.darkened(0.25), 2.0, true))
		line.add_child(icon)
		var text := CraftSkin.vbox(UiTokens.SPACE_XS)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		text.add_child(CraftSkin.label(w.describe(), "CraftBody"))
		var bar := UiResourceBar.new()
		bar.kind = &"xp_combat"
		bar.max_value = 1.0
		bar.value = w.progress
		bar.value_text = "%d%%" % roundi(w.progress * 100.0)
		bar.custom_minimum_size = Vector2(UiTokens.CRAFT_BAR_SIZE.x, 18)
		bar.tooltip_text = "Progress"
		text.add_child(bar)
		for m in w.mistakes:
			text.add_child(CraftSkin.label(m, "CraftWarn", true))
		var resume := CraftSkin.button("Resume", on_resume.bind(w.id), "CraftPrimaryButton", Vector2(160, UiTokens.CRAFT_CONTROL_HEIGHT),
			"Resume\nPicks up where it was put down.")
		resume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(resume)
	return CraftScrollBar.wrap(col)


## Records. `on_pin(record)` toggles a record's pin.
static func records(session: CraftSession, on_pin: Callable) -> Control:
	var col := CraftSkin.vbox(UiTokens.SPACE_M)
	col.add_child(CraftSkin.label("Records", "HeadingLabel"))
	col.add_child(CraftSkin.label("Passing a step by hand stores a record. A recorded step can be repeated instantly at its grade and costs, with no XP. Pinned records are never dropped to make room.", "CraftDim", true))
	var progress := session.progress
	var any := false
	for recipe in session.catalog.recipe_list(true):
		var block := CraftSkin.vbox(UiTokens.SPACE_S)
		var has := false
		for step in recipe.steps:
			if step.automatic:
				continue
			var best := progress.best_manual_grade(recipe.id, step.id)
			var list := progress.records_for(recipe.id, step.id)
			var t := progress.transmute_record(recipe.id, step.id)
			if t != null:
				list.append(t)
			if best < CraftGrade.C and list.is_empty():
				continue
			has = true
			var head := CraftSkin.hbox(UiTokens.SPACE_M)
			block.add_child(head)
			var step_label := CraftSkin.label(step.display_name, "CraftCategory")
			step_label.custom_minimum_size.x = 180
			head.add_child(step_label)
			if best >= CraftGrade.C:
				head.add_child(CraftSkin.label("best by hand", "CraftDim"))
				head.add_child(CraftSkin.grade_badge(best))
			for record in list:
				var row := CraftSkin.hbox(UiTokens.SPACE_M)
				block.add_child(row)
				var pad := Control.new()
				pad.custom_minimum_size.x = 180
				row.add_child(pad)
				row.add_child(CraftSkin.grade_badge(record.grade))
				var text := costs(record)
				if record.transmuted:
					text = "transmuted, " + text
				var l := CraftSkin.label(text, "CraftDim", true)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(l)
				if not record.transmuted:
					var pin := CraftSkin.button("Pinned" if record.pinned else "Pin", on_pin.bind(record), "CraftSecondaryButton",
						Vector2(132, 44), "Pin\nA pinned record is never dropped to make room for others.")
					pin.toggle_mode = true
					pin.button_pressed = record.pinned
					row.add_child(pin)
		if has:
			any = true
			col.add_child(CraftSkin.label(recipe.display_name, "SectionLabel"))
			col.add_child(block)
			col.add_child(CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA))
	if not any:
		col.add_child(CraftSkin.label("None yet.", "CraftBody"))
	return CraftScrollBar.wrap(col)


## "3 mana, 2 stamina, 41 s" for a record.
static func costs(record: CraftRecord) -> String:
	var parts := PackedStringArray()
	parts.append("%s mana" % CraftSkin.num(snappedf(record.mana, 0.1)))
	if not record.transmuted:
		parts.append("%s stamina" % CraftSkin.num(snappedf(record.stamina, 0.1)))
		parts.append("%s s" % CraftSkin.num(snappedf(record.seconds, 0.1)))
	if not record.consumables.is_empty():
		parts.append("extra " + CraftSkin.item_list(record.consumables))
	return ", ".join(parts)
