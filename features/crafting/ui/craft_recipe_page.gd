class_name CraftRecipePage
extends HBoxContainer
## The selected recipe on the crafting page (S08): recipe information in the centre (required
## materials with icon, owned / required and a status marker that is not colour only; the
## manufacturing process as nodes of any length; quantity, Craft, Guide, Practice) and the large
## finished-item illustration in the right third over its own A05 wash.
##
## Presentation only: what can be made, what is missing and every grade come from CraftRun and
## CraftProgress. `material_needs()` restates CraftRun.missing_materials() per item so each row
## can show its count; a test keeps the two in step.

signal craft_pressed(recipe_id: StringName, quantity: int)
signal guide_pressed
signal practice_pressed(recipe_id: StringName, step_id: StringName)

var session: CraftSession
var recipe: CraftRecipe
var preview: CraftRun
var quantity := 1
## The process node chosen for Practice (index into preview.entries), -1 for the first manual.
var chosen_step := -1

var _centre: VBoxContainer
var _art: CraftItemArt
var _nodes: Array[CraftProcessNode] = []
var _quantity: QuantitySelector
var _craft: Button
var _practice: Button


func _init() -> void:
	add_theme_constant_override("separation", UiTokens.SPACE_XL)
	_centre = CraftSkin.vbox(UiTokens.SPACE_M)
	var scroller := CraftScrollBar.wrap(_centre)
	scroller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.size_flags_stretch_ratio = 1.0 - UiTokens.CRAFT_ART_SHARE
	add_child(scroller)
	_art = CraftItemArt.new()
	_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art.size_flags_stretch_ratio = UiTokens.CRAFT_ART_SHARE
	add_child(_art)


func show_recipe(p_session: CraftSession, recipe_id: StringName) -> void:
	session = p_session
	recipe = session.catalog.recipe(recipe_id)
	CraftSkin.clear(_centre)
	_nodes.clear()
	if recipe == null:
		preview = null
		_art.show_item(&"", "", 0)
		_centre.add_child(CraftSkin.label("Pick something to make.", "CraftDim"))
		return
	preview = session.start_run(recipe.id)
	if quantity > max_quantity():
		quantity = max_quantity()
	if chosen_step >= preview.entries.size():
		chosen_step = -1
	_art.show_item(recipe.output_item(), recipe.display_name, recipe.output_quantity())

	var title := CraftSkin.hbox(UiTokens.SPACE_M)
	_centre.add_child(title)
	var heading := CraftSkin.label(recipe.display_name, "HeadingLabel")
	# The chosen recipe's name, in the blacksmithing face and lit.
	UiTheme.light_smithing_label(heading, true)
	title.add_child(heading)
	var mat := session.rules.materials.find(recipe.material)
	var tier: String = session.rules.records_xp.tier_names.get(recipe.tier, String(recipe.tier).capitalize())
	var caption := CraftSkin.label("%s  ·  %s" % [mat.display_name if mat != null else String(recipe.material).capitalize(), tier], "CraftDim")
	caption.size_flags_vertical = Control.SIZE_SHRINK_END
	title.add_child(caption)
	if recipe.description != "":
		_centre.add_child(CraftSkin.label(recipe.description, "CraftDim", true))

	_centre.add_child(_section("Required materials"))
	_centre.add_child(_materials())
	var missing := preview.missing_materials()
	if not missing.is_empty():
		_centre.add_child(CraftSkin.label("Still needed: " + ", ".join(missing) + ".", "CraftWarn", true))

	_centre.add_child(_section("Process", "%d XP in all the first time" % recipe.total_xp()))
	_centre.add_child(_build_process())

	_centre.add_child(_actions())


## Every raw or bought input the whole run still needs, with what Rascal holds: [{item_id, need,
## have, status}]. Things made along the way are counted, as CraftRun.missing_materials() does.
func material_needs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if preview == null:
		return out
	var made := {}
	var needs := {}
	var subs := {}
	var order: Array[StringName] = []
	for i in range(maxi(preview.index, 0), preview.entries.size()):
		var e := preview.entries[i]
		if e.status != CraftChainEntry.Status.PENDING:
			continue
		for item_id: StringName in e.step.inputs:
			var qty: int = e.step.inputs[item_id]
			var from_made := mini(made.get(item_id, 0), qty)
			made[item_id] = made.get(item_id, 0) - from_made
			if qty - from_made > 0:
				if not needs.has(item_id):
					order.append(item_id)
				needs[item_id] = needs.get(item_id, 0) + qty - from_made
				if e.step.input_substitutes.has(item_id):
					subs[item_id] = e.step.input_substitutes[item_id]
		if e.step.has_storable_output():
			made[e.step.output_item] = made.get(e.step.output_item, 0) + e.step.output_quantity
	for item_id in order:
		var have := session.store.count(item_id)
		if subs.has(item_id):
			have += session.store.count(subs[item_id]) * maxi(session.rules.grades.scrap_as_ore, 1)
		var need: int = needs[item_id]
		var status := CraftSkin.Status.READY
		if have <= 0:
			status = CraftSkin.Status.MISSING
		elif have < need:
			status = CraftSkin.Status.SHORT
		out.append({"item_id": item_id, "need": need, "have": have, "status": status})
	return out


## Highest quantity the selector allows: always up to 99 at once (Stalker, December 16). With a
## record for every step they are all repeated from records; otherwise the first is played by
## hand and the rest are repeated from the records it leaves.
func max_quantity() -> int:
	return UiTokens.CRAFT_QUANTITY_MAX if preview != null else 1


## True when several at once can all come from records (no hand-made first copy).
func batch_from_records() -> bool:
	return preview != null and preview.can_repeat_all()


func set_quantity(q: int) -> void:
	quantity = clampi(q, 1, max_quantity())
	if _quantity != null:
		_quantity.refresh(quantity, max_quantity())
	_refresh_craft()


## The step Practice plays: the chosen node, or the first step that can be played by hand.
func practice_step() -> CraftChainEntry:
	if preview == null:
		return null
	if chosen_step >= 0 and not preview.entries[chosen_step].step.automatic:
		return preview.entries[chosen_step]
	for e in preview.entries:
		if not e.step.automatic:
			return e
	return null


func nodes() -> Array[CraftProcessNode]:
	return _nodes


func _section(text: String, note: String = "") -> Control:
	var col := CraftSkin.vbox(UiTokens.SPACE_XS)
	var head := CraftSkin.hbox(UiTokens.SPACE_M)
	col.add_child(head)
	head.add_child(CraftSkin.label(text, "SectionLabel"))
	if note != "":
		var n := CraftSkin.label(note, "CraftDim")
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		head.add_child(n)
	var line := CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA)
	line.custom_minimum_size.y = 8
	col.add_child(line)
	return col


func _materials() -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_XL)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_M)
	var needs := material_needs()
	if needs.is_empty():
		grid.columns = 1
		grid.add_child(CraftSkin.label("Nothing more to gather: every input is made along the way or already held.", "CraftDim", true))
		return grid
	for n in needs:
		var row := CraftSkin.hbox(UiTokens.SPACE_M)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = UiTokens.CRAFT_MATERIAL_SLOT
		slot.focus_mode = Control.FOCUS_NONE
		# Always the icon, even at zero held (never an empty slot); the count is beside it.
		slot.show_stack({"item": CraftItems.def(n.item_id), "qty": 1})
		slot.hint_lines = PackedStringArray(["You hold %d. The whole craft needs %d." % [n.have, n.need]])
		row.add_child(slot)
		var text := CraftSkin.vbox(0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(text)
		text.add_child(CraftSkin.label(CraftItems.base_name(n.item_id), "CraftBody"))
		var count := CraftSkin.label("%d / %d   %s" % [n.have, n.need, CraftSkin.status_word(n.status)], "CraftDim")
		count.add_theme_color_override("font_color", CraftSkin.status_colour(n.status).lerp(UiTokens.IVORY, 0.25))
		text.add_child(count)
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(28, 28)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st: CraftSkin.Status = n.status
		mark.draw.connect(func() -> void: CraftSkin.draw_status(mark, mark.size * 0.5, 12.0, st))
		row.add_child(mark)
	return grid


func _build_process() -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 0)
	flow.add_theme_constant_override("v_separation", UiTokens.SPACE_M)
	var progress := session.progress
	var records_xp := session.rules.records_xp
	var prev_recipe: CraftRecipe = null
	for i in preview.entries.size():
		var e := preview.entries[i]
		# Each connector travels with the node after it, so a wrapped row never ends on an arrow.
		var cell := CraftSkin.hbox(0)
		if i > 0:
			cell.add_child(CraftProcessNode.Connector.new(e.recipe != prev_recipe))
		prev_recipe = e.recipe
		flow.add_child(cell)
		var node := CraftProcessNode.new()
		node.entry = e
		if e.recipe != recipe:
			node.component = e.recipe.display_name
		var tip := PackedStringArray([e.step.display_name])
		if node.component != "":
			tip.append("A step of the %s, made along the way." % node.component.to_lower())
		if not e.step.inputs.is_empty():
			tip.append("Uses " + CraftSkin.item_list(e.step.inputs) + ".")
		if e.status == CraftChainEntry.Status.HELD:
			node.best_grade = e.grade
			node.status_line = "Already made"
			tip.append("Already made: Rascal holds a grade %s result, so this step is skipped." % CraftGrade.letter(e.grade))
		elif e.step.automatic:
			node.status_line = "Automatic"
			tip.append("Needs no play: it takes the grade of what goes into it.")
		else:
			var best := progress.best_manual_grade(e.recipe.id, e.step.id)
			if best >= CraftGrade.C:
				node.best_grade = best
				node.xp_line = "XP %d of %d" % [records_xp.xp_paid_at(e.step.xp_value, best), e.step.xp_value]
				tip.append("Best by hand: grade %s." % CraftGrade.letter(best))
			else:
				node.xp_line = "+%d XP first time" % e.step.xp_value
				tip.append("Not made by hand yet. Worth %d XP the first time." % e.step.xp_value)
			var records := progress.records_for(e.recipe.id, e.step.id)
			var bypass := PackedStringArray()
			if not records.is_empty():
				bypass.append("Record %s" % CraftGrade.letter(records[0].grade))
				tip.append("Can be repeated instantly from a grade %s record (no XP)." % CraftGrade.letter(records[0].grade))
			if progress.knows_transmutation(e.step.operation):
				bypass.append("Transmute")
				tip.append("Can be transmuted with mana (no XP).")
			node.status_line = ", ".join(bypass)
		if node.component != "":
			tip.append("Component: %s" % node.component)
		tip.append("Click to choose it for Practice.")
		node.tooltip_text = "\n".join(tip)
		node.chosen = i == chosen_step
		node.pressed.connect(_choose_step.bind(i))
		cell.add_child(node)
		_nodes.append(node)
	return flow


func _choose_step(i: int) -> void:
	chosen_step = i if not preview.entries[i].step.automatic else -1
	for k in _nodes.size():
		_nodes[k].chosen = k == chosen_step
	_refresh_practice()


func _actions() -> Control:
	var col := CraftSkin.vbox(UiTokens.SPACE_S)
	col.add_child(CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA))
	var row := CraftSkin.hbox(UiTokens.SPACE_L)
	col.add_child(row)
	_quantity = QuantitySelector.new()
	_quantity.changed.connect(set_quantity)
	row.add_child(_quantity)
	_craft = CraftSkin.button("Craft", func() -> void: craft_pressed.emit(recipe.id, quantity), "CraftPrimaryButton", UiTokens.CRAFT_ACTION_BUTTON)
	row.add_child(_craft)
	row.add_child(CraftSkin.button("Guide", func() -> void: guide_pressed.emit(), "CraftSecondaryButton", UiTokens.CRAFT_ACTION_BUTTON,
		"Guide\nThe recipe card: inputs, steps, temperatures and which tool suits which job."))
	_practice = CraftSkin.button("Practice", _on_practice, "CraftSecondaryButton", UiTokens.CRAFT_ACTION_BUTTON)
	row.add_child(_practice)
	_quantity.refresh(quantity, max_quantity())
	_refresh_craft()
	_refresh_practice()
	return col


func _on_practice() -> void:
	var e := practice_step()
	if e != null:
		practice_pressed.emit(e.recipe.id, e.step.id)


func _refresh_craft() -> void:
	if _craft == null or preview == null:
		return
	if quantity > 1:
		_craft.text = "Craft %d" % quantity
		if batch_from_records():
			_craft.disabled = false
			_craft.tooltip_text = "Craft %d\nRepeats every step %d times from its records: instant, recorded costs, no XP. Stops early if materials run out." % [quantity, quantity]
		else:
			var missing := preview.current_step_missing()
			_craft.disabled = not missing.is_empty()
			_craft.tooltip_text = "Craft %d\nYou play the first one by hand; the other %d are then repeated from the records it leaves: instant, recorded costs, no XP. Stops early if materials run out." % [quantity, quantity - 1]
			if _craft.disabled:
				_craft.tooltip_text += "\nMissing for the first step: " + ", ".join(missing) + "."
		return
	_craft.text = "Craft"
	var first_missing := preview.current_step_missing()
	_craft.disabled = not first_missing.is_empty()
	if _craft.disabled:
		_craft.tooltip_text = "Craft\nMissing for the first step: " + ", ".join(first_missing) + "."
	else:
		_craft.tooltip_text = "Craft\nShows every step across the top and starts with the first one."
	_craft.tooltip_text += "\nUp to %d at once: raise the count beside the button." % max_quantity()


func _refresh_practice() -> void:
	if _practice == null:
		return
	var e := practice_step()
	_practice.disabled = e == null
	_practice.tooltip_text = "Practice\nTry %s freely: nothing is used up, recorded or paid. Click a process node to choose another step." % (e.step.display_name.to_lower() if e != null else "a step")


## B09 quantity selector: one capsule backing, minus / number / plus as separate live controls.
class QuantitySelector extends PanelContainer:
	signal changed(quantity: int)

	var value := 1
	var limit := 1
	var _minus: Button
	var _plus: Button
	var _label: Label

	func _init() -> void:
		theme_type_variation = "CraftQuantity"
		custom_minimum_size = UiTokens.CRAFT_QUANTITY_SIZE
		var row := CraftSkin.hbox(0)
		add_child(row)
		_minus = CraftSkin.button("−", func() -> void: changed.emit(value - 1), "CraftStepper", Vector2(52, 0), "Fewer")
		row.add_child(_minus)
		_label = CraftSkin.label("1", "CraftBody")
		_label.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_BOLD))
		_label.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_label)
		_plus = CraftSkin.button("+", func() -> void: changed.emit(value + 1), "CraftStepper", Vector2(52, 0), "More")
		row.add_child(_plus)

	func refresh(p_value: int, p_limit: int) -> void:
		value = p_value
		limit = p_limit
		_label.text = str(value)
		_minus.disabled = value <= 1
		_plus.disabled = value >= limit
		_plus.tooltip_text = "More"
		tooltip_text = "Quantity\nHow many to make, up to %d at once." % limit

	func _make_custom_tooltip(for_text: String) -> Object:
		return CraftSkin.tooltip(for_text)
