class_name CraftGuideCard
extends PanelContainer
## The Guide: the recipe card, openable at any time from the step bar. It pauses the minigame.
## Inputs, steps, temperature bands by colour and number, which tool suits which job, and the
## "Minigame speed" setting (BLACKSMITHING_DESIGN.md sections 4.6 and 14).

signal closed
signal speed_chosen(speed: float)

var _box: VBoxContainer


func _init() -> void:
	add_theme_stylebox_override("panel", CraftUi.panel_style(Color(0.13, 0.12, 0.1, 0.99), 18))
	custom_minimum_size = Vector2(640, 0)
	_box = CraftUi.vbox(6)
	add_child(_box)


## `chain` is the run's entries (or a recipe's steps wrapped as entries); `minigame_lines` are
## extra lines from the minigame that is open, if any.
func show_guide(recipe: CraftRecipe, chain: Array[CraftChainEntry], rules: CraftRules, current_speed: float, minigame_lines: Array[String] = []) -> void:
	CraftUi.clear(_box)
	_box.add_child(CraftUi.label("Guide: %s" % recipe.display_name, 22))
	if recipe.description != "":
		_box.add_child(CraftUi.label(recipe.description, 13, CraftUi.MUTED, true))

	_box.add_child(CraftUi.label("Steps", 16))
	var seen := {}
	for e in chain:
		var s := e.step
		var line := "%s" % s.display_name
		if not s.inputs.is_empty():
			line += ": uses " + CraftUi.item_list(s.inputs)
		if s.has_storable_output():
			line += ", makes %d %s" % [s.output_quantity, CraftItems.base_name(s.output_item)]
		var where := PackedStringArray()
		if s.station != &"":
			where.append("at the " + String(s.station).replace("_", " "))
		if not s.tools.is_empty():
			where.append("with " + " and ".join(s.tools.map(func(t: StringName) -> String: return String(t))))
		if not where.is_empty():
			line += " (" + ", ".join(where) + ")"
		if s.automatic:
			line += ". Automatic."
		elif not s.has_storable_output():
			line += ". Cannot be stored: the next step follows straight away."
		_box.add_child(CraftUi.label("  " + line, 13, CraftUi.TEXT, true))
		var def := CraftMinigames.find(s.operation)
		if not s.automatic and def.guide_text != "" and not seen.has(def):
			seen[def] = true
			_box.add_child(CraftUi.label("      " + def.guide_text, 12, CraftUi.MUTED, true))

	var material := rules.materials.find(recipe.material)
	if material != null and not material.working_values.is_empty():
		_box.add_child(CraftUi.label("%s temperatures (forge degrees)" % material.display_name, 16))
		var bands := [
			["Smelting", &"smelt_band_min", &"smelt_band_max", " (ideal %s)", &"smelt_ideal", Color(1.0, 0.82, 0.3)],
			["Pouring", &"pour_min", &"pour_max", "; colder than this it starts to freeze", &"", Color(1.0, 0.62, 0.25)],
			["Forging", &"forge_band_min", &"forge_band_max", "; blows do half below %s", &"forge_half_below", Color(0.95, 0.42, 0.2)],
		]
		for b in bands:
			if not material.working_values.has(b[1]):
				continue
			var extra: String = b[3] % CraftUi.num(material.value(b[4])) if b[4] != &"" else b[3]
			var text := "  %s: %s to %s%s" % [b[0], CraftUi.num(material.value(b[1])), CraftUi.num(material.value(b[2])), extra]
			if b[0] == "Forging" and material.working_values.has(&"forge_burn_above"):
				text += ", it burns above %s" % CraftUi.num(material.value(&"forge_burn_above"))
			_box.add_child(_swatch_line(b[5], text))
		if material.working_values.has(&"quench_min_temperature"):
			_box.add_child(_swatch_line(Color(0.45, 0.7, 0.95), "  Quenching: go in at %s or hotter; %s is the right medium" % [
				CraftUi.num(material.value(&"quench_min_temperature")), String(material.quench_medium)]))

	_box.add_child(CraftUi.label("Which tool suits which job", 16))
	for m in rules.materials.materials:
		var note := "%s tools are the %s ones: force %s, stamina %s per action." % [m.display_name, String(m.weight_class), CraftUi.num(m.force_per_action), CraftUi.num(m.stamina_per_action)]
		if not m.safe_on_hot_work:
			note += " Never on hot work: they scorch above %s and burn." % CraftUi.num(m.safe_temperature)
		_box.add_child(CraftUi.label("  " + note, 12, CraftUi.MUTED, true))
	_box.add_child(CraftUi.label("  A tool's grade never limits the grade you can reach. A lower grade does less per action and is less forgiving.", 12, CraftUi.MUTED, true))

	for line in minigame_lines:
		_box.add_child(CraftUi.label("  " + line, 13, CraftUi.TEXT, true))

	_box.add_child(CraftUi.label("Minigame speed", 16))
	var row := CraftUi.hbox(8)
	_box.add_child(row)
	for option in rules.speed.speed_options:
		var b := CraftUi.button("%d%%" % roundi(option * 100.0), func() -> void: speed_chosen.emit(option), Vector2(70, 32))
		b.toggle_mode = true
		b.button_pressed = is_equal_approx(option, current_speed)
		row.add_child(b)
	_box.add_child(CraftUi.label("Slower speeds slow the whole minigame and its timers together. There is no XP, grade or record penalty.", 12, CraftUi.MUTED, true))

	var close := CraftUi.button("Close the Guide", func() -> void: closed.emit(), Vector2(160, 38))
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_box.add_child(close)


func _swatch_line(colour: Color, text: String) -> Control:
	var row := CraftUi.hbox(6)
	var swatch := ColorRect.new()
	swatch.color = colour
	swatch.custom_minimum_size = Vector2(14, 14)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)
	row.add_child(CraftUi.label(text.strip_edges(), 13))
	return row
