class_name UiPreviewSections
extends RefCounted
## The UI preview's sections for the components built during the UI overhaul (F5 to S12, N03 to
## N05), so one scrolling page shows every one of them live, at the native 1080p layout:
##   HUD             hotbar slots, quest tracker, tutorial window, XP and load bars, status
##                   buildup on the health bar, the R1 info panel
##   Pack and home   filter bar, item grid, rich item tooltip, home storage, the attic bed panel
##   Character       the Hero and Professions pages of the pack window
##   Dialogue        the indigo panel with speaker, choices and symbols; both portraits
##   Combat          the combat log window and the Flow Mode settings panel
##   Crafting skin   the profession skin's buttons, fields, grade badges, step chips, recipe rows,
##                   footer vitals and the plain developer buttons
##   Settings and developer tools   the settings screen (opens over the preview) and DevTheme
##
## Every item, stack, quest, log line and stat here is SAMPLE DATA for the preview, never game
## data: nothing in this file changes the game's state, except the Flow Mode panel, which is the
## real settings panel and edits the real Flow Mode settings (as it does from the hotbar).


## All overhaul sections in page order. `host` is the preview, for overlays that cover it.
## Each is named "Overhaul<Part>" (the capture shoots each one).
static func build_all(host: Control) -> Array[Control]:
	var out: Array[Control] = [hud(), pack_and_home(), character(), dialogue(), combat(), crafting(),
		settings_and_dev(host)]
	var names := ["Hud", "PackAndHome", "Character", "Dialogue", "Combat", "Crafting", "SettingsAndDev"]
	for i in out.size():
		out[i].name = "Overhaul" + names[i]
	return out


# --- HUD ---------------------------------------------------------------------------------------

static func hud() -> Control:
	var box := section("HUD (F5, S01 to S04): hotbar slots, quest tracker, tutorial, XP, load, status buildup")
	var kit := ToolBelt.starting_kit()
	var pick: ToolInstance = kit.tools[0] if not kit.tools.is_empty() else null
	var row := flow()
	var slot := func(caption: String, setup: Callable) -> void:
		var s := UiHotbarSlot.new()
		setup.call(s)
		row.add_child(captioned(s, caption))
	slot.call("Action", func(s: UiHotbarSlot) -> void:
		s.kind = &"action"; s.icon_id = "icon_action_quick_attack"; s.cost = 1; s.key_text = "1")
	slot.call("Tool in hand", func(s: UiHotbarSlot) -> void:
		s.kind = &"tool"; s.tool = pick; s.item = pick.def if pick != null else null; s.in_hand = true; s.key_text = "2")
	slot.call("Item x3", func(s: UiHotbarSlot) -> void:
		s.kind = &"item"; s.item = sample_item(&"rope"); s.count = 3; s.key_text = "3")
	slot.call("Item, +1 action", func(s: UiHotbarSlot) -> void:
		s.kind = &"item"; s.item = sample_item(&"trail_bread"); s.count = 2; s.retrieval = true; s.key_text = "4")
	slot.call("From the Shimmer", func(s: UiHotbarSlot) -> void:
		s.kind = &"item"; s.item = sample_item(&"wooden_support"); s.count = 5; s.from_shimmer = true; s.key_text = "5")
	slot.call("Key clash", func(s: UiHotbarSlot) -> void:
		s.kind = &"action"; s.icon_id = "icon_action_dash"; s.cost = 1; s.key_text = "Q"; s.key_conflict = true)
	slot.call("Hover", func(s: UiHotbarSlot) -> void:
		s.kind = &"action"; s.icon_id = "icon_action_full_parry"; s.cost = 2; s.preview_state = &"hover"; s.key_text = "E")
	slot.call("Empty", func(s: UiHotbarSlot) -> void: s.key_text = "8")
	slot.call("Rebind mode", func(s: UiHotbarSlot) -> void:
		s.kind = &"action"; s.icon_id = "icon_action_support"; s.cost = 1; s.rebind_mode = true; s.key_text = "9")
	box.add_child(row)

	var row2 := flow()
	var tracker := HudQuestTracker.new()
	tracker.set_quest("Clear the kobold den", PackedStringArray(["0/3 runts delivered", "✓ Talk to Dame Vespera"]),
		"Supplies: rope x2, bread x3")
	row2.add_child(captioned(tracker, "Quest tracker (J1)"))
	var info := UiNineSlice.new()
	info.texture = UiTheme.tex(UiTokens.INFO_PANEL)
	info.margins = [UiTokens.INFO_PANEL_MARGIN, UiTokens.INFO_PANEL_MARGIN, UiTokens.INFO_PANEL_MARGIN, UiTokens.INFO_PANEL_MARGIN]
	info.custom_minimum_size = UiTokens.INFO_PANEL_SIZE * 0.75
	var info_text := dense("Kobold runt 2\nHealth 14 / 20\nFrost: standard")
	info_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.add_child(info_text)
	row2.add_child(captioned(info, "R1 info panel (nine-slice)"))
	var tut_holder := Control.new()
	tut_holder.custom_minimum_size = Vector2(HudTutorialWindow.WIDTH * UiTheme.text_scale(), 200)
	_tutorial(tut_holder)
	row2.add_child(captioned(tut_holder, "Tutorial window (Got it shows it again)"))
	box.add_child(row2)

	var row3 := flow()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	col.custom_minimum_size.x = 620
	var combat := UiXpBar.new()
	combat.show_track(sample_track(&"combat", "Combat", &"combat", 4, 45, 120, 405, "icon_xp_combat", &"sword"))
	col.add_child(combat)
	var mining := UiXpBar.new()
	mining.show_track(sample_track(&"mining", "Mining", &"skill", 7, 118, 120, 1290, "icon_skill_mining", &"basic_pickaxe"))
	col.add_child(mining)
	var feed := UiXpBar.new(true)
	feed.show_track(sample_track(&"blacksmithing", "Blacksmithing", &"skill", 2, 60, 100, 160,
		"icon_skill_blacksmithing", &"boughsteel_pickaxe"), 25)
	col.add_child(feed)
	row3.add_child(captioned(col, "XP bars: card rows and the compact HUD feed (+25 just gained)"))
	var load_col := VBoxContainer.new()
	load_col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	load_col.custom_minimum_size.x = 460
	var load := CarryLoad.new(sample_pack(), ToolBelt.starting_kit())
	var weight := UiWeightBar.new()
	weight.bind(load)
	weight.set_preview(12.0)
	load_col.add_child(weight)
	var weight_small := UiWeightBar.new(true)
	weight_small.bind(load)
	load_col.add_child(weight_small)
	row3.add_child(captioned(load_col, "Load bar (with +12 lb preview) and its compact form"))
	box.add_child(row3)

	var row4 := flow()
	for spec: Array in [[[&"freeze", 45, StatusSet.Severity.STANDARD]], [[&"freeze", 90, StatusSet.Severity.ADVANCED]],
			[[&"freeze", 30, StatusSet.Severity.NONE], [&"poisoned", 60, StatusSet.Severity.STANDARD]]]:
		var bar := UiResourceBar.new()
		bar.kind = &"health"
		bar.value = 70
		bar.custom_minimum_size = Vector2(320, UiTokens.BAR_HEIGHT)
		var overlay := UiStatusOverlay.new()
		var statuses := StatusSet.new()
		for e: Array in spec:
			statuses.put(e[0], e[1], e[2], 1, 40, 80)
		overlay.statuses = statuses
		bar.add_child(overlay)
		row4.add_child(captioned(bar, UiStatusOverlay.describe(statuses.entries()).replace("\n", "; ")))
	box.add_child(row4)
	return box


## A tutorial window in `holder`, at its top left (the HUD would centre it under the minimap).
static func _tutorial(holder: Control) -> void:
	var tut := HudTutorialWindow.new()
	holder.add_child(tut)
	tut.open("Supports", "Press [b]R[/b] to place a wooden support. Cave-ins start where no support reaches.")
	# After the window's own deferred placement.
	(func() -> void: tut.position = Vector2.ZERO).call_deferred()
	tut.dismissed.connect(_tutorial.bind(holder))


# --- Pack, shop, storage, home --------------------------------------------------------------------

static func pack_and_home() -> Control:
	var box := section("Pack, shop and home (S05, S07, N04): filters, item grid, rich tooltip, storage, bed")
	var row := flow()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	var bar := UiFilterBar.new()
	col.add_child(bar)
	var grid := UiItemGrid.new(6, 2)
	var pack := sample_pack()
	grid.show_inventory(pack, UiItemSlot.Kind.PACK)
	col.add_child(grid)
	bar.changed.connect(func() -> void: grid.apply_filter(bar))
	row.add_child(captioned(col, "Filter bar over an item grid: toggle a symbol to dim the rest"))
	var stack := {"item": sample_item(&"iron_ore"), "qty": 17}
	var tip := PanelContainer.new()
	tip.theme_type_variation = &"TooltipPanel"
	tip.add_child(UiItemTooltip.build(ItemInspection.spec(stack)))
	row.add_child(captioned(tip, "Rich item tooltip (iron ore x17)"))
	box.add_child(row)

	var row2 := flow()
	var storage := HomeStorageWindow.new()
	var rack := Inventory.new(12)
	rack.add(sample_item(&"coal"), 6)
	rack.add(sample_item(&"wooden_support"), 4)
	var storage_pack := sample_pack()
	storage.open(storage_pack, rack, CarryLoad.new(storage_pack, ToolBelt.starting_kit()))
	storage.closed.connect(func() -> void: storage.visible = true)
	row2.add_child(captioned(storage, "Home storage (sample pack and rack; moves stay in the preview)"))
	var bed := HomeBedPanel.new()
	var rest := SampleSurvival.new()
	bed.add_child(rest)
	bed.open(rest)
	bed.closed.connect(func() -> void: bed.visible = true)
	row2.add_child(captioned(bed, "Attic bed (sample stats; Sleep rests the sample only)"))
	box.add_child(row2)
	return box


## A stand-in for the survival feature so the bed panel has numbers to preview: sample stats, and a
## rest that only touches them.
class SampleSurvival extends Node:
	var stats: PlayerStats
	var rest_message := ""

	func _init() -> void:
		stats = PlayerStats.new(SurvivalFeature.DEFAULT_CONFIG)
		stats.health = stats.max_health() * 0.35
		stats.mana = stats.max_mana() * 0.3
		stats.sprint_reserve = 0.0

	func rest_at_home() -> void:
		stats.home_rest()
		rest_message = "Slept at home (preview)."


# --- Character pages ------------------------------------------------------------------------------

static func character() -> Control:
	var box := section("Character (N03): the Hero, Professions and Level up (work in progress) pages of the pack window (live data)")
	for page: Control in [HudHeroPage.new(), HudProfessionsPage.new(), HudLevelUpPage.new()]:
		var frame := UiFrame.new()
		frame.custom_minimum_size = Vector2(1500, 0)
		frame.add_child(page)
		box.add_child(frame)
		page.call(&"refresh")
	return box


# --- Dialogue -------------------------------------------------------------------------------------

static func dialogue() -> Control:
	var box := section("Dialogue (S10): panel, speaker, choices with their symbols, two portraits")
	var row := flow()
	var left := UiDialoguePortrait.new(&"left")
	left.custom_minimum_size = Vector2(220, 300)
	left.show_speaker("rascal", "Rascal")
	left.active = false
	row.add_child(captioned(left, "Listening (dimmed)"))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(820, 500)
	var panel := UiDialoguePanel.new()
	panel.tail = UiDialoguePanel.Tail.LEFT
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 60.0  # room for the tail, clear of the portrait beside it
	holder.add_child(panel)
	panel.set_speaker("Dame Vespera", &"right")
	var line := Label.new()
	line.text = "The runts took the lower tunnels. Bring them back to me, alive if you can."
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", UiTokens.FONT_DIALOGUE)
	panel.body.add_child(line)
	var choices := [
		{"text": "I'll find them.", "highlight": DialogueRunner.HIGHLIGHT_QUEST, "symbols": [DialogueRunner.SYMBOL_QUEST_OFFER]},
		{"text": "Here are the captives.", "highlight": DialogueRunner.HIGHLIGHT_QUEST, "symbols": [DialogueRunner.SYMBOL_QUEST_TURN_IN]},
		{"text": "Who are you, exactly?", "highlight": DialogueRunner.HIGHLIGHT_TEMPORARY, "symbols": [DialogueRunner.SYMBOL_TEMPORARY]},
		{"text": "Goodbye.", "highlight": DialogueRunner.HIGHLIGHT_NONE, "symbols": []},
	]
	for i in choices.size():
		panel.body.add_child(UiDialogueChoice.new(i, choices[i]))
	row.add_child(captioned(holder, "Panel with the left tail"))
	var right := UiDialoguePortrait.new(&"right")
	right.custom_minimum_size = Vector2(220, 300)
	right.show_speaker("vespera", "Dame Vespera", &"stern")
	right.active = true
	row.add_child(captioned(right, "Speaking (gold edge)"))
	var symbols := HBoxContainer.new()
	symbols.add_theme_constant_override("separation", UiTokens.SPACE_M)
	for s: StringName in [DialogueRunner.SYMBOL_QUEST_OFFER, DialogueRunner.SYMBOL_QUEST_TURN_IN, DialogueRunner.SYMBOL_TEMPORARY]:
		symbols.add_child(captioned(UiDialogueSymbol.new(s), String(s).replace("_", " ")))
	row.add_child(symbols)
	box.add_child(row)
	return box


# --- Combat -----------------------------------------------------------------------------------

static func combat() -> Control:
	var box := section("Combat (S03, N05): combat log window, Flow Mode settings")
	var row := flow()
	var combat_log := UiCombatLog.new()
	combat_log.custom_minimum_size = Vector2(520, 320)
	combat_log.names = {"Rascal": UiTokens.MIST, "Kobold runt 1": UiTokens.HEALTH}
	combat_log.set_round(2)
	for l in ["Round 2.", "Rascal attacks Kobold runt 1: d20 14 + 3 = 17 vs 12. Hit for 6 damage.",
			"Kobold runt 1 attacks Rascal: d20 4 + 1 = 5 vs 13. Miss.",
			"Rascal attacks Kobold runt 1: d20 20 + 3 = 23 vs 12. Critical hit for 12 damage."]:
		combat_log.add_line(l)
	row.add_child(captioned(combat_log, "Combat log (sample lines)"))
	var flow_panel := FlowModePanel.new()
	flow_panel.open()
	flow_panel.closed.connect(func() -> void: flow_panel.open())
	row.add_child(captioned(flow_panel, "Flow Mode settings (the real settings: changes here apply to the game)"))
	box.add_child(row)
	return box


# --- Crafting skin ------------------------------------------------------------------------------

static func crafting() -> Control:
	var box := section("Crafting skin (S08, S09): buttons, fields, grades, step chips, recipe rows, footer")
	var skin := VBoxContainer.new()
	skin.add_theme_constant_override("separation", UiTokens.SPACE_M)
	CraftSkin.apply(skin)
	box.add_child(skin)
	var row := flow()
	row.add_child(captioned(CraftSkin.button("Craft", Callable(), "CraftPrimaryButton", Vector2(200, 0)), "Primary (B07)"))
	row.add_child(captioned(CraftSkin.button("Practice", Callable(), "CraftSecondaryButton", Vector2(200, 0)), "Secondary (B08)"))
	var disabled := CraftSkin.button("Craft", Callable(), "CraftPrimaryButton", Vector2(200, 0))
	disabled.disabled = true
	row.add_child(captioned(disabled, "Primary, disabled"))
	var tabs := HBoxContainer.new()
	var group := ButtonGroup.new()
	for t in ["Recipes", "Records"]:
		var tab := CraftSkin.button(t, Callable(), "CraftTab", Vector2(170, 0))
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = t == "Recipes"
		tabs.add_child(tab)
	row.add_child(captioned(tabs, "Tabs (B01)"))
	var drop := OptionButton.new()
	drop.theme_type_variation = &"CraftDropdown"
	for o in ["All tiers", "Basic", "Boughsteel"]:
		drop.add_item(o)
	drop.custom_minimum_size = Vector2(240, 0)
	CraftSkin.style_dropdown_list(drop.get_popup())
	row.add_child(captioned(drop, "Dropdown (B05)"))
	var search := LineEdit.new()
	search.theme_type_variation = &"CraftSearch"
	search.placeholder_text = "Search recipes"
	search.custom_minimum_size = Vector2(280, 0)
	row.add_child(captioned(search, "Search (B06)"))
	skin.add_child(row)

	var row2 := flow()
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation", UiTokens.SPACE_S)
	for g: int in [CraftGrade.S, CraftGrade.A, CraftGrade.B, CraftGrade.C, CraftGrade.F]:
		badges.add_child(CraftSkin.grade_badge(g))
	row2.add_child(captioned(badges, "Grade badges (F with a cross)"))
	var rules := CraftRules.load_default()
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", UiTokens.SPACE_S)
	for spec: Array in [["Smelt", &"smelt", CraftChainEntry.Status.DONE, CraftGrade.A, false],
			["Forge", &"forge", CraftChainEntry.Status.FAILED, CraftGrade.F, false],
			["Quench", &"quench", CraftChainEntry.Status.PENDING, CraftGrade.NONE, true],
			["Assemble", &"assemble", CraftChainEntry.Status.PENDING, CraftGrade.NONE, false]]:
		var chip := CraftStepChip.new()
		chip.grades = rules.grades
		chip.title = spec[0]
		chip.operation = spec[1]
		chip.status = spec[2]
		chip.grade = spec[3]
		chip.current = spec[4]
		chip.pip_grade = CraftGrade.B if spec[2] == CraftChainEntry.Status.PENDING else CraftGrade.NONE
		chips.add_child(chip)
	row2.add_child(captioned(chips, "Step chips: done A, failed F, current, pending"))
	skin.add_child(row2)

	var row3 := flow()
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 420
	var catalog := CraftCatalog.load_default()
	var listed := catalog.recipe_list(true)
	for i in mini(listed.size(), 3):
		var r := CraftRecipeRow.new()
		r.setup(listed[i], i < 2, "")
		r.selected = i == 0
		rows.add_child(r)
	row3.add_child(captioned(rows, "Recipe rows: selected, normal, locked"))
	var vitals := CraftVitalsBar.new()
	vitals.mana_bar.value = 64
	vitals.mana_bar.value_text = "64 / 100"
	vitals.stamina_bar.value = 80
	vitals.stamina_bar.value_text = "8 / 10"
	row3.add_child(captioned(vitals, "Footer vitals: mana and working stamina"))
	var dev := HBoxContainer.new()
	dev.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	for t in ["Developer", "Grade C", "Grade B"]:
		var b := CraftSkin.button(t, Callable(), "CraftDevButton", Vector2(64, 34))
		b.toggle_mode = t != "Developer"
		b.button_pressed = t == "Grade B"
		dev.add_child(b)
	row3.add_child(captioned(dev, "Plain developer buttons (drawer)"))
	skin.add_child(row3)
	return box


# --- Settings and developer tools ---------------------------------------------------------------

static func settings_and_dev(host: Control) -> Control:
	var box := section("Settings (S06) and developer styling (S12)")
	var row := flow()
	var open := Button.new()
	open.text = "Open the settings screen"
	open.custom_minimum_size = UiTokens.BUTTON_MIN
	open.pressed.connect(func() -> void: open_settings(host))
	row.add_child(captioned(open, "Full screen; Back or Esc returns here"))

	var dev := PanelContainer.new()
	DevTheme.apply(dev)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	dev.add_child(col)
	var title := Label.new()
	title.text = "Test and debug settings"
	title.theme_type_variation = &"DevTitle"
	col.add_child(title)
	var heading := Label.new()
	heading.text = "Go to"
	heading.theme_type_variation = &"DevHeading"
	col.add_child(heading)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiTokens.SPACE_S)
	for t in ["Hub (F12)", "New cave (F9)"]:
		var b := Button.new()
		b.text = t
		buttons.add_child(b)
	var on := Button.new()
	on.toggle_mode = true
	on.button_pressed = true
	on.text = "ON"
	buttons.add_child(on)
	col.add_child(buttons)
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", UiTokens.SPACE_S)
	var seed_box := LineEdit.new()
	seed_box.placeholder_text = "seed number"
	seed_box.custom_minimum_size.x = UiTokens.DEV_SEED_WIDTH
	fields.add_child(seed_box)
	var spin := SpinBox.new()
	spin.step = 0.25
	spin.value = 4.5
	spin.custom_minimum_size.x = UiTokens.DEV_SPIN_WIDTH
	fields.add_child(spin)
	col.add_child(fields)
	var note := Label.new()
	note.text = "Plain styling: developer controls never borrow the painted art."
	note.theme_type_variation = &"DevNote"
	col.add_child(note)
	row.add_child(captioned(dev, "DevTheme (F10 panel, crafting developer drawer rule)"))
	box.add_child(row)
	return box


## Opens the real settings screen over the preview, on the pause menu's dim; Back closes it again.
static func open_settings(host: Control) -> SettingsScreen:
	var open_now := host.get_node_or_null(^"PreviewSettings")
	if open_now != null and not open_now.is_queued_for_deletion():
		return open_now.get_child(1) as SettingsScreen
	var cover := Control.new()
	cover.name = "PreviewSettings"
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = UiTokens.PAUSE_DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(dim)
	var s := SettingsScreen.new()
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.has_rebind_target = func() -> bool: return false
	s.back_requested.connect(cover.queue_free)
	cover.add_child(s)
	host.add_child(cover)
	s.refresh()
	return s


# --- Sample data and helpers -----------------------------------------------------------------------

static func sample_item(id: StringName) -> ItemDef:
	var def: ItemDef = Defs.item(id) if Defs.has_item(id) else null
	if def == null:
		def = ItemDef.new()
		def.id = id
		def.display_name = String(id).capitalize()
		def.placeholder_color = UiTokens.MIST
	return def


## A small pack of sample stacks (not Rascal's).
static func sample_pack() -> Inventory:
	var inv := Inventory.new(12)
	for pair: Array in [[&"iron_ore", 17], [&"coal", 6], [&"rope", 2], [&"trail_bread", 3],
			[&"wooden_support", 8], [&"tungsten_ore", 4], [&"trufula_root", 2]]:
		var def := sample_item(pair[0])
		if def != null:
			inv.add(def, pair[1])
	return inv


static func sample_track(id: StringName, label: String, kind: StringName, level: int, into: int,
		needed: int, total: int, icon: String, item: StringName) -> Dictionary:
	return {"id": id, "label": label, "kind": kind, "level": level, "into": into, "needed": needed,
		"total": total, "icon": icon, "item": item, "detail": "Sample track (preview)."}


static func section(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.SPACE_M)
	var l := Label.new()
	l.text = title
	l.theme_type_variation = &"SectionLabel"
	box.add_child(l)
	return box


static func flow() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", UiTokens.SPACE_XL)
	row.add_theme_constant_override("v_separation", UiTokens.SPACE_L)
	return row


static func dense(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DenseLabel"
	return l


static func captioned(c: Control, caption: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(c)
	var l := dense(caption)
	l.add_theme_font_size_override("font_size", 13)
	v.add_child(l)
	return v
