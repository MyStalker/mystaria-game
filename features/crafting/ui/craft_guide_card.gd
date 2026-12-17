class_name CraftGuideCard
extends PanelContainer
## The Guide: the recipe card, openable at any time from the recipe page or the step bar (S09
## shared chrome on the B10 card, native 1080p). The screen pauses the minigame clock while it is
## open. Inputs, steps, temperature bands by colour and number, which tool suits which job, and
## the "Minigame speed" setting (BLACKSMITHING_DESIGN.md sections 4.6 and 14).

signal closed
signal speed_chosen(speed: float)

var _box: VBoxContainer


func _init() -> void:
	theme_type_variation = "CraftCard"
	custom_minimum_size = Vector2(UiTokens.CRAFT_GUIDE_WIDTH, 0)
	_box = CraftSkin.vbox(UiTokens.SPACE_S)
	add_child(_box)


## `chain` is the run's entries (or a recipe's steps wrapped as entries); `minigame_lines` are
## extra lines from the minigame that is open, if any.
func show_guide(recipe: CraftRecipe, chain: Array[CraftChainEntry], rules: CraftRules, current_speed: float, minigame_lines: Array[String] = []) -> void:
	CraftSkin.clear(_box)
	var head := CraftSkin.hbox(UiTokens.SPACE_L)
	_box.add_child(head)
	var title := CraftSkin.label("Guide: %s" % recipe.display_name, "HeadingLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if recipe.description != "":
		_box.add_child(CraftSkin.label(recipe.description, "CraftDim", true))

	_section("Steps")
	var seen := {}
	for e in chain:
		var s := e.step
		var line := "%s" % s.display_name
		if not s.inputs.is_empty():
			line += ": uses " + CraftSkin.item_list(s.inputs)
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
		var row := CraftSkin.hbox(UiTokens.SPACE_M)
		_box.add_child(row)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var op := s.operation
		icon.draw.connect(func() -> void: CraftSkin.draw_operation(icon, icon.size * 0.5, 11.0, op, UiTokens.MIST))
		row.add_child(icon)
		var col := CraftSkin.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(CraftSkin.label(line, "CraftBody", true))
		var def := CraftMinigames.find(s.operation)
		if not s.automatic and def.guide_text != "" and not seen.has(def):
			seen[def] = true
			col.add_child(CraftSkin.label(def.guide_text, "CraftDim", true))

	var material := rules.materials.find(recipe.material)
	if material != null and not material.working_values.is_empty():
		_section("%s temperatures (forge degrees)" % material.display_name)
		var bands := [
			["Smelting", &"smelt_band_min", &"smelt_band_max", " (ideal %s)", &"smelt_ideal", UiTokens.CRAFT_BAND_SMELT],
			["Pouring", &"pour_min", &"pour_max", "; colder than this it starts to freeze", &"", UiTokens.CRAFT_BAND_POUR],
			["Forging", &"forge_band_min", &"forge_band_max", "; blows do half below %s", &"forge_half_below", UiTokens.CRAFT_BAND_FORGE],
		]
		for b in bands:
			if not material.working_values.has(b[1]):
				continue
			var extra: String = b[3] % CraftSkin.num(material.value(b[4])) if b[4] != &"" else b[3]
			var text := "%s: %s to %s%s" % [b[0], CraftSkin.num(material.value(b[1])), CraftSkin.num(material.value(b[2])), extra]
			if b[0] == "Forging" and material.working_values.has(&"forge_burn_above"):
				text += ", it burns above %s" % CraftSkin.num(material.value(&"forge_burn_above"))
			_box.add_child(_swatch_line(b[5], text))
		if material.working_values.has(&"quench_min_temperature"):
			_box.add_child(_swatch_line(UiTokens.CRAFT_BAND_QUENCH, "Quenching: go in at %s or hotter; %s is the right medium" % [
				CraftSkin.num(material.value(&"quench_min_temperature")), String(material.quench_medium)]))

	_section("Which tool suits which job")
	for m in rules.materials.materials:
		var note := "%s tools are the %s ones: force %s, stamina %s per action." % [m.display_name, String(m.weight_class), CraftSkin.num(m.force_per_action), CraftSkin.num(m.stamina_per_action)]
		if not m.safe_on_hot_work:
			note += " Never on hot work: they scorch above %s and burn." % CraftSkin.num(m.safe_temperature)
		_box.add_child(CraftSkin.label(note, "CraftDim", true))
	_box.add_child(CraftSkin.label("A tool's grade never limits the grade you can reach. A lower grade does less per action and is less forgiving.", "CraftDim", true))

	if not minigame_lines.is_empty():
		_section("This step")
		for line in minigame_lines:
			_box.add_child(CraftSkin.label(line, "CraftBody", true))

	_section("Minigame speed")
	var row := CraftSkin.hbox(UiTokens.SPACE_S)
	_box.add_child(row)
	for option in rules.speed.speed_options:
		var b := CraftSkin.button("%d%%" % roundi(option * 100.0), func() -> void: speed_chosen.emit(option), "CraftTab", Vector2(130, UiTokens.CRAFT_CONTROL_HEIGHT))
		b.toggle_mode = true
		b.button_pressed = is_equal_approx(option, current_speed)
		row.add_child(b)
	_box.add_child(CraftSkin.label("Slower speeds slow the whole minigame and its timers together. There is no XP, grade or record penalty. The minigame is paused while the Guide is open.", "CraftDim", true))

	var close := CraftSkin.button("Close the Guide", func() -> void: closed.emit(), "CraftPrimaryButton", Vector2(240, UiTokens.CRAFT_CONTROL_HEIGHT))
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_box.add_child(close)


func _section(text: String) -> void:
	_box.add_child(CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA))
	_box.add_child(CraftSkin.label(text, "SectionLabel"))


## A temperature band: colour swatch with its numbers in words (never colour alone). The swatch is
## Morrie's neutral grey pigment (09 workshop UI) tinted by the band's colour token; a flat
## ColorRect without it.
func _swatch_line(colour: Color, text: String) -> Control:
	var row := CraftSkin.hbox(UiTokens.SPACE_M)
	var pigment := CraftSharedArt.square("crafting_guide_card_swatch", 20.0)
	var swatch: Control
	if pigment != null:
		var tr := TextureRect.new()
		tr.texture = pigment
		tr.modulate = colour.lightened(0.15)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		swatch = tr
	else:
		var cr := ColorRect.new()
		cr.color = colour
		swatch = cr
	swatch.custom_minimum_size = Vector2(20, 20)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(swatch)
	var words := CraftSkin.label(text.strip_edges(), "CraftBody", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	return row
