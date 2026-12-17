class_name CraftScreen
extends Control
## The crafting screen (S08): the full-screen, borderless watercolor profession page at native
## 1080p. Header (title banner, profession badge with level and XP), navigation (Crafting,
## Unfinished Projects, Records), the catalogue on the left, the selected recipe in the centre and
## its finished item in the right third, and a footer with mana, working stamina and Leave. A run
## replaces the header with the step bar and plays each step on the stage; the footer stays.
## Developer switches live in a plain drawer opened from the footer.
##
## Everything it decides comes from CraftRun; this file is presentation. Art and sizes come from
## CraftSkin and the CRAFT_* tokens.

signal close_requested
## Room mode (plays_in_room): a run was chosen (or picked up) here; it is played in the
## illustrated room, step by step, not on this screen.
signal run_ready(run: CraftRun)
## Room mode: the step played here finished (minigame done or given up). Null review: it could
## not start (see run.last_error).
signal step_played(review: CraftStepReview)
## Room mode: the step was put down part-way and kept as unfinished work.
signal run_put_down(workpiece: CraftWorkpiece)
## Room mode: Practice was chosen (or Again after a practice): the menu closes and the room
## points at the step's station; the room calls play_practice() when it is clicked.
signal practice_ready(recipe_id: StringName, step_id: StringName)
## Room mode: the practice result card was closed (Done): the menu is showing again.
signal practice_closed

enum Mode { HOME, CHOICE, PLAYING, REVIEW, SUMMARY, PRACTICE }
enum Page { CRAFTING, PROJECTS, RECORDS }

const PAGE_NAMES := ["Crafting", "Unfinished Projects", "Records"]

var session: CraftSession
var run: CraftRun
## Rascal's tool belt, when there is one (in the world): lets a crafted pickaxe be equipped.
var belt: ToolBelt
## False for the stand-alone test workshop scene, which has nothing to close back to.
var closable: bool = true
## True when the screen is the attic's Blacksmithing menu (Stalker, 2026-12-15): choosing what to
## make here hands the run to the room (run_ready), where the selector arrow points at each
## station; the room calls play_step() to play one step's minigame here and gets step_played.
## Quantities above one still repeat from records here, as before.
var plays_in_room: bool = false:
	set(v):
		plays_in_room = v
		if _close_button != null:
			_close_button.text = "Back to the room (Esc)" if v else "Leave (Esc)"
var mode: Mode = Mode.HOME
var page: Page = Page.CRAFTING
var selected_recipe: StringName = &""
var dev_drawer: CraftDevDrawer

var _header: HBoxContainer
var _title: Label
## The painted heading over `_title` while it reads "Blacksmithing" (lit while hovered).
var _title_art: TextureRect
var _title_lit := false
var _xp: UiXpBar
var _tabs: Array[Button] = []
var _top_divider: TextureRect
var _step_bar: CraftStepBar
var _content: Control
var _home_body: Control
var _catalogue: CraftCatalogue
var _recipe_page: CraftRecipePage
var _stage: Control
var _vitals: CraftVitalsBar
var _message: Label
var _close_button: Button
var _give_up_button: Button
var _dev_button: Button
var _guide_layer: Control
var _guide: CraftGuideCard
var _minigame: CraftMinigame
var _practice_step: Array = []
var _assemble_time := 0.0
var _assembling := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	CraftSkin.apply(self)


func _ready() -> void:
	_build_frame()
	CraftAudio.register_cues("res://features/crafting/audio/cues/")
	# The minigame speed can also change in the pause menu's settings (S06).
	PauseMenu.closed.connect(_on_pause_menu_closed)
	if session != null:
		open(session)


## Shows the screen for a session.
func open(p_session: CraftSession) -> void:
	session = p_session
	if _content == null:
		return
	session.clock.speed = CraftSettings.minigame_speed(session.rules.speed)
	_vitals.session = session
	dev_drawer.session = session
	dev_drawer.belt = belt
	if selected_recipe == &"":
		var list := session.catalog.recipe_list(true)
		for r in list:
			if r.id == &"boughsteel_pickaxe":
				selected_recipe = r.id
		if selected_recipe == &"" and not list.is_empty():
			selected_recipe = list[0].id
	run = null
	_go_home()


## True while a step is in play or a melt is waiting: closing now would lose work.
func is_busy() -> bool:
	return mode == Mode.PLAYING or mode == Mode.PRACTICE or _assembling \
			or (run != null and not run.is_finished() and run.carry_active)


func _process(delta: float) -> void:
	if session == null:
		return
	if mode != Mode.PLAYING:
		# Between steps the pool refills in real time.
		session.stamina.regen(delta)
	if _assembling:
		_assemble_time -= delta
		_stage.queue_redraw()
		if _assemble_time <= 0.0:
			_assembling = false
			CraftAudio.play(&"craft_assemble")
			_show_review(run.run_automatic())


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		# Anything else (mid-minigame) falls through to the pause menu, which freezes the minigame.
		if _guide_layer.visible:
			_close_guide()
			get_viewport().set_input_as_handled()
		elif dev_drawer.visible:
			dev_drawer.visible = false
			get_viewport().set_input_as_handled()
		elif mode == Mode.HOME and closable:
			close_requested.emit()
			get_viewport().set_input_as_handled()


# --- Frame ------------------------------------------------------------------------------------

func _build_frame() -> void:
	# A01: the whole-screen backdrop, cropped to cover any aspect.
	var backdrop := TextureRect.new()
	backdrop.texture = UiTheme.tex(UiTokens.CRAFT_BACKDROP)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var root := CraftSkin.vbox(UiTokens.SPACE_S)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = UiTokens.CRAFT_PAGE_MARGIN
	root.offset_right = -UiTokens.CRAFT_PAGE_MARGIN
	root.offset_top = UiTokens.SPACE_XL
	add_child(root)

	_header = _build_header()
	root.add_child(_header)
	_step_bar = CraftStepBar.new()
	_step_bar.visible = false
	_step_bar.guide_pressed.connect(_open_guide)
	root.add_child(_step_bar)
	_top_divider = CraftSkin.divider()
	root.add_child(_top_divider)

	_content = Control.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.clip_contents = true
	root.add_child(_content)
	_home_body = Control.new()
	_home_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(_home_body)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.draw.connect(_draw_stage)
	_stage.visible = false
	_content.add_child(_stage)

	_catalogue = CraftCatalogue.new()
	_catalogue.recipe_selected.connect(_select_recipe)
	_recipe_page = CraftRecipePage.new()
	_recipe_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_page.craft_pressed.connect(_on_craft_pressed)
	_recipe_page.guide_pressed.connect(_open_guide)
	_recipe_page.practice_pressed.connect(_start_practice)

	root.add_child(_build_footer())

	dev_drawer = CraftDevDrawer.new()
	dev_drawer.anchor_left = 1.0
	dev_drawer.anchor_right = 1.0
	dev_drawer.anchor_bottom = 1.0
	dev_drawer.offset_left = -UiTokens.CRAFT_DRAWER_WIDTH - UiTokens.CRAFT_PAGE_MARGIN
	dev_drawer.offset_right = -UiTokens.CRAFT_PAGE_MARGIN
	dev_drawer.offset_top = UiTokens.CRAFT_HEADER_HEIGHT
	dev_drawer.offset_bottom = -UiTokens.CRAFT_FOOTER_HEIGHT - UiTokens.SPACE_S
	dev_drawer.changed.connect(func(message: String) -> void:
		_go_home()
		_say(message))
	dev_drawer.speed_chosen.connect(_on_speed_chosen)
	add_child(dev_drawer)

	_guide_layer = ColorRect.new()
	(_guide_layer as ColorRect).color = UiTokens.CRAFT_SHADE
	_guide_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_guide_layer.visible = false
	add_child(_guide_layer)
	var column := CraftSkin.hbox(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_top = UiTokens.SPACE_XL
	column.offset_bottom = -UiTokens.SPACE_XL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_guide_layer.add_child(column)
	var center := CenterContainer.new()
	_guide = CraftGuideCard.new()
	_guide.closed.connect(_close_guide)
	_guide.speed_chosen.connect(_on_speed_chosen)
	center.add_child(_guide)
	var scroller := CraftScrollBar.wrap(center)
	scroller.custom_minimum_size.x = UiTokens.CRAFT_GUIDE_WIDTH + UiTokens.CRAFT_SCROLL_WIDTH + UiTokens.SPACE_S
	column.add_child(scroller)


func _build_header() -> HBoxContainer:
	var header := CraftSkin.hbox(UiTokens.SPACE_XL)
	header.custom_minimum_size.y = UiTokens.CRAFT_HEADER_HEIGHT - UiTokens.SPACE_XL
	# A02 ivory parchment brushstroke behind the profession name.
	var banner := Control.new()
	banner.custom_minimum_size = Vector2(440, 76)
	banner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stroke := TextureRect.new()
	stroke.texture = UiTheme.tex(UiTokens.CRAFT_TITLE_BANNER)
	stroke.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stroke.stretch_mode = TextureRect.STRETCH_SCALE
	stroke.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(stroke)
	_title = CraftSkin.label("Blacksmithing", "CraftTitleInk")
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_child(_title)
	# Morrie's painted BLACKSMITHING heading (09 shared UI) over the live label, which stays in the
	# tree for screen readers and for every other title (Practice: ...). Idle, lit on hover.
	_title_art = TextureRect.new()
	_title_art.name = "TitleArt"
	_title_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_art.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(_title_art)
	banner.mouse_entered.connect(func() -> void:
		_title_lit = true
		_sync_title())
	banner.mouse_exited.connect(func() -> void:
		_title_lit = false
		_sync_title())
	header.add_child(banner)
	_sync_title()
	# Profession badge (the profession's item icon until it has art), level and XP bar.
	_xp = UiXpBar.new()
	_xp.custom_minimum_size.x = 460
	_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_xp)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var tabs := CraftSkin.hbox(UiTokens.SPACE_S)
	tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(tabs)
	var group := ButtonGroup.new()
	for i in PAGE_NAMES.size():
		var t := CraftSkin.button(PAGE_NAMES[i], show_page.bind(i), "CraftTab", UiTokens.CRAFT_TAB_SIZE)
		t.toggle_mode = true
		t.button_group = group
		t.button_pressed = i == page
		tabs.add_child(t)
		_tabs.append(t)
	return header


func _build_footer() -> Control:
	var footer := Control.new()
	footer.custom_minimum_size.y = UiTokens.CRAFT_FOOTER_HEIGHT
	# A06 dark footer backing, wider than the page so its painted ends fall off the edges.
	var backing := TextureRect.new()
	backing.texture = UiTheme.tex(UiTokens.CRAFT_FOOTER)
	backing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backing.stretch_mode = TextureRect.STRETCH_SCALE
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backing.offset_left = -UiTokens.CRAFT_PAGE_MARGIN * 2
	backing.offset_right = UiTokens.CRAFT_PAGE_MARGIN * 2
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(backing)
	var row := CraftSkin.hbox(UiTokens.SPACE_L)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UiTokens.SPACE_L
	row.offset_right = -UiTokens.SPACE_L
	footer.add_child(row)
	_vitals = CraftVitalsBar.new()
	_vitals.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_vitals)
	_message = CraftSkin.label("", "CraftWarn", true)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.size_flags_vertical = Control.SIZE_FILL
	row.add_child(_message)
	_dev_button = CraftSkin.button("Developer", func() -> void: dev_drawer.toggle(), "CraftDevButton", Vector2(120, 36),
		"Developer controls\nTest switches: forge and tool grades, speed, free materials.")
	_dev_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_dev_button)
	_give_up_button = CraftSkin.button("Give up this step (F)", _on_give_up, "CraftSecondaryButton", Vector2(0, UiTokens.CRAFT_CONTROL_HEIGHT),
		"Give up\nAbandons the step. Its inputs are lost; half the metal comes back as scrap.")
	_give_up_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_give_up_button.visible = false
	row.add_child(_give_up_button)
	_close_button = CraftSkin.button("Back to the room (Esc)" if plays_in_room else "Leave (Esc)", func() -> void: close_requested.emit(), "CraftSecondaryButton", UiTokens.CRAFT_ACTION_BUTTON,
		"Leave the workshop")
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_close_button)
	return footer


func _set_mode(p_mode: Mode) -> void:
	mode = p_mode
	var in_run := run != null and mode != Mode.HOME and mode != Mode.PRACTICE
	_step_bar.visible = in_run
	_header.visible = not in_run
	_top_divider.visible = not in_run
	_home_body.visible = mode == Mode.HOME
	_stage.visible = mode != Mode.HOME
	for t in _tabs:
		t.visible = mode == Mode.HOME
	_give_up_button.visible = mode == Mode.PLAYING or mode == Mode.PRACTICE
	_give_up_button.text = "Stop practising" if mode == Mode.PRACTICE else "Give up this step (F)"
	_close_button.visible = closable and mode == Mode.HOME
	_dev_button.visible = mode == Mode.HOME
	if mode != Mode.HOME:
		dev_drawer.visible = false
	if mode != Mode.PRACTICE:
		_title.text = "Blacksmithing"
	_sync_title()
	if in_run:
		_step_bar.refresh()


## Shows the painted heading for the plain "Blacksmithing" title (the label stays, invisible, for
## screen readers); any other title is the live label alone.
func _sync_title() -> void:
	if _title_art == null:
		return
	var art := CraftSharedArt.heading(_title_lit, UiTokens.CRAFT_HEADING_ART_HEIGHT) if _title.text == "Blacksmithing" else null
	_title_art.texture = art
	_title_art.visible = art != null
	_title.self_modulate.a = 0.0 if art != null else 1.0


func _say(text: String) -> void:
	_message.text = text


func _clear_stage() -> void:
	CraftSkin.clear(_stage)
	_minigame = null
	_stage.queue_redraw()


## Puts `content` in the middle of the stage, scrollable if it is tall.
func _center_on_stage(content: Control) -> void:
	var center := CenterContainer.new()
	center.add_child(content)
	var scroller := CraftScrollBar.wrap(center)
	scroller.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroller.offset_top = UiTokens.SPACE_L
	scroller.offset_bottom = -UiTokens.SPACE_L
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.add_child(scroller)


## A B10 card with a column inside, `width` wide: [panel, column].
func _card(width: float = UiTokens.CRAFT_CARD_WIDTH) -> Array:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "CraftCard"
	panel.custom_minimum_size = Vector2(width, 0)
	var box := CraftSkin.vbox(UiTokens.SPACE_M)
	panel.add_child(box)
	return [panel, box]


# --- Home: header, navigation and the three pages ---------------------------------------------

func _go_home() -> void:
	run = null
	_clear_stage()
	_set_mode(Mode.HOME)
	_refresh_header()
	_build_page()


func _refresh_header() -> void:
	var info := session.progress.level_info(session.rules, session.catalog)
	_xp.show_track({"kind": &"skill", "label": info.tier_name, "level": info.level,
		"into": roundi(info.xp_into_level), "needed": roundi(info.xp_per_level),
		"total": session.progress.total_xp(&"blacksmithing"), "item": "boughsteel_pickaxe",
		"detail": "%s: %d of %d tier XP. The next tier opens at %d." % [info.tier_name, info.tier_xp, info.tier_total, roundi(info.next_tier_at)]})
	var waiting := session.workshop.workpieces.size() if session.workshop != null else 0
	_tabs[Page.PROJECTS].text = PAGE_NAMES[Page.PROJECTS] + (" (%d)" % waiting if waiting > 0 else "")


## Switches the navigation page (Crafting, Unfinished Projects, Records).
func show_page(p: int) -> void:
	page = p as Page
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == page)
	if mode == Mode.HOME:
		_build_page.call_deferred()


func _build_page() -> void:
	# The catalogue and recipe page are kept (they hold the filter, search and quantity).
	for keep: Control in [_catalogue, _recipe_page]:
		if keep.get_parent() != null:
			keep.get_parent().remove_child(keep)
	CraftSkin.clear(_home_body)
	match page:
		Page.CRAFTING:
			var columns := CraftSkin.hbox(UiTokens.SPACE_L)
			columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			columns.offset_top = UiTokens.SPACE_S
			columns.offset_bottom = -UiTokens.SPACE_S
			_home_body.add_child(columns)
			columns.add_child(_catalogue)
			columns.add_child(CraftSkin.divider(true))
			columns.add_child(_recipe_page)
			_catalogue.bind(session, selected_recipe)
			_recipe_page.show_recipe(session, selected_recipe)
		Page.PROJECTS:
			_add_page_body(CraftLedgerPages.projects(session, _resume_workpiece))
		Page.RECORDS:
			_add_page_body(CraftLedgerPages.records(session, _toggle_pin))


func _add_page_body(body: Control) -> void:
	_home_body.add_child(CraftSkin.wash(0.55))
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_top = UiTokens.SPACE_M
	body.offset_left = UiTokens.SPACE_XL
	# A ledger reads as a column: its rows (and their Pin and Resume buttons) stop short of the art.
	body.anchor_right = 0.0
	body.offset_right = UiTokens.SPACE_XL + UiTokens.CRAFT_LEDGER_WIDTH
	body.offset_bottom = -UiTokens.SPACE_S
	_home_body.add_child(body)


func _select_recipe(recipe_id: StringName) -> void:
	selected_recipe = recipe_id
	_recipe_page.chosen_step = -1
	_recipe_page.quantity = 1
	_say("")
	_recipe_page.show_recipe(session, selected_recipe)


func _resume_workpiece(workpiece_id: int) -> void:
	var w := session.workshop.workpiece(workpiece_id)
	if w == null:
		_go_home()
		return
	selected_recipe = w.recipe_id
	run = session.resume_run(w)
	if run == null:
		_go_home()
		return
	if plays_in_room:
		run_ready.emit(run)
		return
	_step_bar.bind(run, session.rules.grades)
	_say("Picked up: %s." % w.describe())
	_enter_step()


func _toggle_pin(record: CraftRecord) -> void:
	session.progress.set_pinned(record, not record.pinned)
	_build_page.call_deferred()


## Test switch kept for captures: same as the developer drawer's.
func _set_transmutations(known: bool) -> void:
	dev_drawer.set_transmutations(known)


# --- A run --------------------------------------------------------------------------------------

## How many times the recipe's coal Rascal should carry into a craft that burns coal (Stalker,
## 2026-12-17: "Add a warning strongly suggesting the player enter with triple the minimum coal
## amount to craft if they begin to craft while missing coal"). The furnace eats more coal while
## it smelts; with none left the fire dies and the step is an F.
const COAL_SAFETY_MULTIPLE := 3


## The Craft button: warns first when Rascal carries less coal than COAL_SAFETY_MULTIPLE times
## what the recipe uses (the player can still go ahead).
func _on_craft_pressed(recipe_id: StringName, quantity: int) -> void:
	var warn := coal_warning(recipe_id, quantity)
	if warn.is_empty():
		_on_craft(recipe_id, quantity)
	else:
		_show_coal_warning(recipe_id, quantity, warn)


## {} when there is coal enough, else {"need", "have", "suggest"}: `need` the coal the recipe takes
## for `quantity`, `suggest` that plus twice one craft's worth (triple for the one played by hand;
## copies from records burn no extra coal).
func coal_warning(recipe_id: StringName, quantity: int = 1) -> Dictionary:
	var recipe := session.catalog.recipe(recipe_id)
	if recipe == null:
		return {}
	var per := 0
	var burns := false
	for s: CraftStepDef in recipe.steps:
		per += int(s.inputs.get(&"coal", 0))
		burns = burns or s.operation in [&"smelt", &"sinter"]
	if per <= 0 or not burns:
		return {}
	var need := per * maxi(quantity, 1)
	var suggest := need + per * (COAL_SAFETY_MULTIPLE - 1)
	var have := session.store.count(&"coal") if session.store != null else 0
	if have >= suggest:
		return {}
	return {"need": need, "have": have, "suggest": suggest}


func _show_coal_warning(recipe_id: StringName, quantity: int, warn: Dictionary) -> void:
	_clear_stage()
	_set_mode(Mode.CHOICE)
	var card := _card()
	var box: VBoxContainer = card[1]
	box.add_child(CraftSkin.label("Bring more coal first", "HeadingLabel"))
	var short: bool = warn.have < warn.need
	var lead: String = "You have %d coal, and this craft needs %d just to start." % [warn.have, warn.need] if short \
			else "You have %d coal. This craft takes %d, but the furnace burns more while it smelts." % [warn.have, warn.need]
	box.add_child(CraftSkin.label(lead, "CraftWarn", true))
	box.add_child(CraftSkin.label("We strongly suggest carrying at least %d coal (three times the minimum). If the fire runs out of coal it dies, and the step ends as an F." % warn.suggest, "CraftBody", true))
	var row := CraftSkin.hbox(UiTokens.SPACE_M)
	box.add_child(row)
	row.add_child(CraftSkin.button("Back", _go_home, "CraftSecondaryButton", UiTokens.CRAFT_ACTION_BUTTON))
	row.add_child(CraftSkin.button("Craft anyway", func() -> void: _on_craft(recipe_id, quantity), "CraftPrimaryButton", UiTokens.CRAFT_ACTION_BUTTON))
	_center_on_stage(card[0])


## Up to 99 at once (Stalker, December 16): with a record for every step they all come from
## records; otherwise the first is played by hand and the rest come from the records it leaves.
func _on_craft(recipe_id: StringName, quantity: int) -> void:
	if quantity > 1 and session.start_run(recipe_id).can_repeat_all():
		_repeat_whole(recipe_id, quantity)
	else:
		_start_run(recipe_id, quantity - 1)


func _start_run(recipe_id: StringName, batch_more: int = 0) -> void:
	run = session.start_run(recipe_id)
	run.batch_more = maxi(batch_more, 0)
	run.batch_total = 1 + run.batch_more
	if plays_in_room:
		run_ready.emit(run)
		return
	_step_bar.bind(run, session.rules.grades)
	_say("")
	_enter_step()


## Repeats the whole item `count` times from records (instant, no XP). Stops at the first run
## that cannot be repeated all the way.
func _repeat_whole(recipe_id: StringName, count: int = 1) -> void:
	var res := session.make_from_records(recipe_id, maxi(count, 1))
	if res.run != null:
		run = res.run
		_step_bar.bind(run, session.rules.grades)
	_show_summary(res.reviews, res.made, count)


## The hand-made first copy of a batch is done: the rest come from its records.
func _finish_batch() -> void:
	var first := run
	var res := first.finish_batch()
	if res.is_empty():
		_go_home()
		return
	if res.run != null and not res.reviews.is_empty():
		run = res.run
		_step_bar.bind(run, session.rules.grades)
	_show_summary(res.reviews, 1 + res.made, first.batch_total, 1)


## Shows whatever the run needs next: the choice for the next step, or home when it is over.
func _enter_step() -> void:
	_clear_stage()
	if run == null or run.is_finished():
		_go_home()
		return
	_set_mode(Mode.CHOICE)
	var e := run.current()
	if e.step.automatic and run.automatic_option().ok:
		# Assembly: a brief fit-and-wedge animation, then the result.
		_assembling = true
		_assemble_time = 0.8
		_stage.queue_redraw()
		return
	_show_choice()


func _show_choice() -> void:
	_clear_stage()
	_set_mode(Mode.CHOICE)
	var e := run.current()
	var card := _card()
	var box: VBoxContainer = card[1]
	box.add_child(CraftSkin.label("Next step: %s" % e.step.display_name, "HeadingLabel"))
	var uses := "Uses " + CraftSkin.item_list(e.step.inputs) + "." if not e.step.inputs.is_empty() else "Works the metal from the step before."
	box.add_child(CraftSkin.label(uses, "CraftDim", true))
	var best := run.best_possible(run.index)
	var best_row := CraftSkin.hbox(UiTokens.SPACE_M)
	box.add_child(best_row)
	best_row.add_child(CraftSkin.label("Best possible:", "CraftBody"))
	best_row.add_child(CraftSkin.grade_badge(best.grade, 32))
	var why := CraftSkin.label(best.reason if best.reason != "" else "Nothing limits this step.", "CraftDim", true)
	why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best_row.add_child(why)

	if run.has_input_choice():
		var best_inputs := CheckBox.new()
		best_inputs.text = "Use my best materials (otherwise the lowest grade that will do)"
		best_inputs.tooltip_text = "By default a step uses the lowest grade you hold, so better stock is kept. Tick this to use the best instead: the step can then reach a higher grade."
		best_inputs.focus_mode = Control.FOCUS_NONE
		best_inputs.button_pressed = run.use_best_inputs
		best_inputs.toggled.connect(func(on: bool) -> void:
			run.use_best_inputs = on
			_step_bar.refresh()
			_show_choice.call_deferred())
		box.add_child(best_inputs)

	if e.step.automatic:
		var auto := run.automatic_option()
		box.add_child(CraftSkin.label(auto.reason, "CraftWarn", true))
		box.add_child(CraftSkin.button("Try again", _enter_step, "CraftPrimaryButton", UiTokens.CRAFT_ACTION_BUTTON))
	else:
		var manual := run.manual_option()
		var def := CraftMinigames.find(e.step.operation)
		var real := CraftMinigames.has_real(e.step.operation) and not CraftMinigames.force_stand_in
		var play := CraftSkin.button("Play it" if real else "Play it (stand-in sliders)", _on_play, "CraftPrimaryButton",
			Vector2(340, UiTokens.CRAFT_CONTROL_HEIGHT), ("Play it\n" + def.guide_text) if def.guide_text != "" else "")
		play.disabled = not manual.ok
		play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(play)
		if not manual.ok:
			box.add_child(CraftSkin.label(manual.reason, "CraftWarn", true))

		var options := run.repeat_options()
		if not options.is_empty():
			box.add_child(CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA))
			box.add_child(CraftSkin.label("Repeat a record (instant, no XP)", "SectionLabel"))
		for option in options:
			var record: CraftRecord = option.record
			var row := CraftSkin.hbox(UiTokens.SPACE_M)
			box.add_child(row)
			row.add_child(CraftSkin.grade_badge(record.grade, 36))
			var text := "Repeat at grade %s: %s" % [CraftGrade.letter(record.grade), CraftLedgerPages.costs(record)]
			if record.transmuted:
				text = "Transmute again at grade %s: %s" % [CraftGrade.letter(record.grade), CraftLedgerPages.costs(record)]
			var b := CraftSkin.button(text, _on_repeat.bind(record), "CraftSecondaryButton", Vector2(0, UiTokens.CRAFT_CONTROL_HEIGHT), option.reason)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.disabled = not option.ok
			row.add_child(b)
			if not option.ok:
				box.add_child(CraftSkin.label(option.reason, "CraftWarn", true))
		if run.can_repeat_all() and run.index < run.entries.size() - 1:
			var rest := CraftSkin.button("Repeat everything that is left", _on_repeat_rest, "CraftSecondaryButton",
				Vector2(380, UiTokens.CRAFT_CONTROL_HEIGHT))
			rest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			box.add_child(rest)

		var transmute := run.transmute_option()
		if transmute.visible:
			box.add_child(CraftSkin.divider(false, UiTokens.CRAFT_CATEGORY_DIVIDER_ALPHA))
			var b := CraftSkin.button("%s (%s mana)" % [session.rules.transmutation.button_label, CraftSkin.num(transmute.mana)], _on_transmute,
				"CraftSecondaryButton", Vector2(380, UiTokens.CRAFT_CONTROL_HEIGHT),
				"Transmute\nPerfect speed and accuracy for this step. Needs no tools and no station. Costs real mana, pays no XP, cannot beat its inputs.")
			b.disabled = not transmute.ok
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			box.add_child(b)
			if not transmute.ok:
				box.add_child(CraftSkin.label(transmute.reason, "CraftWarn", true))

	var foot := CraftSkin.hbox(UiTokens.SPACE_M)
	foot.alignment = BoxContainer.ALIGNMENT_END
	if run.can_stop():
		foot.add_child(CraftSkin.button("Stop here", _on_stop, "CraftSecondaryButton", Vector2(180, UiTokens.CRAFT_CONTROL_HEIGHT),
			"Stop here\nKeep what has been made so far and finish another time."))
	elif run.carry_active:
		foot.add_child(CraftSkin.button("Give up (the melt is lost)", _on_give_up, "CraftSecondaryButton", Vector2(0, UiTokens.CRAFT_CONTROL_HEIGHT),
			"Give up\nMolten metal cannot be stored. Giving up is an F: half the metal comes back as scrap."))
	if foot.get_child_count() > 0:
		box.add_child(foot)
	_center_on_stage(card[0])


func _on_play() -> void:
	var ctx := run.begin_manual()
	if ctx == null:
		_say(run.last_error)
		_show_choice()
		return
	_say("")
	_clear_stage()
	_set_mode(Mode.PLAYING)
	CraftAudio.play(&"craft_step_start")
	_open_minigame(ctx, _on_minigame_finished)


## Room mode: plays the current step of `p_run` (begun in the room) here, on the stage, with the
## step bar on top. False (and step_played(null)) if it cannot start.
func play_step(p_run: CraftRun) -> bool:
	run = p_run
	_step_bar.bind(run, session.rules.grades)
	var ctx := run.begin_manual()
	if ctx == null:
		step_played.emit(null)
		return false
	_say("")
	_clear_stage()
	_set_mode(Mode.PLAYING)
	CraftAudio.play(&"craft_step_start")
	_open_minigame(ctx, _on_minigame_finished)
	return true


## Room mode: back to the menu's page after a step, without the review card (the room shows the
## grade on its step strip).
func _hand_back_to_room(review: CraftStepReview) -> void:
	_clear_stage()
	_set_mode(Mode.HOME)
	_refresh_header()
	_build_page()
	step_played.emit(review)


func _open_minigame(ctx: CraftMinigameContext, on_finished: Callable) -> void:
	var def := CraftMinigames.find(ctx.operation)
	_minigame = def.scene.instantiate() as CraftMinigame
	_stage.add_child(_minigame)
	_minigame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minigame.finished.connect(on_finished, CONNECT_DEFERRED)
	_minigame.begin(ctx)


func _on_minigame_finished(result: CraftMinigameResult) -> void:
	var review := run.finish_manual(result)
	if plays_in_room:
		if review == null and result.suspended:
			var put_down := run.suspended_workpiece
			_go_home()
			_say("Put down: %s. Pick it up again under Unfinished Projects." % (put_down.describe() if put_down != null else "the work"))
			run_put_down.emit(put_down)
		else:
			_hand_back_to_room(review)
		return
	if review == null and result.suspended:
		var w := run.suspended_workpiece
		_go_home()
		_say("Put down: %s. Pick it up again under Unfinished Projects." % (w.describe() if w != null else "the work"))
		return
	_show_review(review)


func _on_repeat(record: CraftRecord) -> void:
	var review := run.repeat(record)
	if review == null:
		_say(run.last_error)
		_show_choice()
		return
	_show_review(review)


func _on_repeat_rest() -> void:
	var reviews := run.repeat_all()
	_show_summary(reviews, 1 if run.outcome == &"completed" else 0, 1)


func _on_transmute() -> void:
	var review := run.transmute()
	if review == null:
		_say(run.last_error)
		_show_choice()
		return
	CraftAudio.play(&"craft_transmute")
	_show_review(review)


func _on_stop() -> void:
	run.stop()
	_go_home()


func _on_give_up() -> void:
	if mode == Mode.PRACTICE:
		_go_home()
		return
	if _guide_layer.visible:
		_close_guide()
	var review := run.abandon()
	if plays_in_room:
		_hand_back_to_room(review)
		return
	if review != null:
		_show_review(review)
	else:
		_go_home()


func _show_review(review: CraftStepReview) -> void:
	_clear_stage()
	_set_mode(Mode.REVIEW)
	if review == null:
		_say(run.last_error)
		_show_choice()
		return
	_say("")
	CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(review.grade).to_lower()))
	if review.new_record:
		CraftAudio.play(&"craft_record")
	var card := CraftReviewCard.new()
	card.show_review(review, session.rules, run.is_finished())
	card.continue_pressed.connect(_enter_step)
	card.stop_pressed.connect(_on_stop)
	if run.is_finished() and run.batch_more > 0 and run.outcome == &"completed":
		card.close_pressed.connect(_finish_batch)
	else:
		card.close_pressed.connect(_go_home)
	_center_on_stage(card)


## After repeating from records: one line per step of the last item and what came out. `made` of
## `asked` items were finished, the first `by_hand` of them played by hand.
func _show_summary(reviews: Array[CraftStepReview], made: int = 1, asked: int = 1, by_hand: int = 0) -> void:
	_clear_stage()
	_set_mode(Mode.SUMMARY)
	var card := _card()
	var box: VBoxContainer = card[1]
	if reviews.is_empty() and by_hand > 0:
		box.add_child(CraftSkin.label("Made %d of %d by hand" % [made, asked], "HeadingLabel"))
		box.add_child(CraftSkin.label("The other %d could not be repeated: %s" % [asked - made, run.batch_error if run.batch_error != "" else run.last_error], "CraftWarn", true))
	elif reviews.is_empty():
		box.add_child(CraftSkin.label("Nothing could be repeated.", "HeadingLabel"))
		box.add_child(CraftSkin.label(run.last_error, "CraftWarn", true))
	else:
		box.add_child(CraftSkin.label("Repeated from records", "HeadingLabel"))
		for review in reviews:
			var row := CraftSkin.hbox(UiTokens.SPACE_M)
			box.add_child(row)
			row.add_child(CraftSkin.grade_badge(review.grade, 32))
			row.add_child(CraftSkin.label(review.step_name, "CraftBody"))
		if run.outcome == &"completed":
			CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(run.result_grade).to_lower()))
			var made_text := "Made: %s." % CraftItems.label(run.result_item, run.result_grade)
			if asked > 1 and by_hand > 0:
				made_text = "Made %d of %d: the first by hand, the rest from its records (%s each)." % [made, asked, CraftItems.label(run.result_item, run.result_grade)]
			elif asked > 1:
				made_text = "Made %d of %d: %s each." % [made, asked, CraftItems.label(run.result_item, run.result_grade)]
			box.add_child(CraftSkin.label(made_text, "CraftGood", true))
		elif asked > 1 and made > 0:
			var how := " (the first by hand)" if by_hand > 0 else ""
			box.add_child(CraftSkin.label("Made %d of %d%s before a step could not be repeated: %s" % [made, asked, how, run.last_error], "CraftWarn", true))
		box.add_child(CraftSkin.label("Repeats charge the recorded costs and pay no XP.", "CraftDim"))
	var foot := CraftSkin.hbox(UiTokens.SPACE_M)
	foot.alignment = BoxContainer.ALIGNMENT_END
	if run.is_finished():
		box.add_child(foot)
		foot.add_child(CraftSkin.button("Done", _go_home, "CraftPrimaryButton", Vector2(180, UiTokens.CRAFT_CONTROL_HEIGHT)))
	else:
		box.add_child(CraftSkin.label("The rest has no usable record. Carry on by hand.", "CraftWarn"))
		box.add_child(foot)
		foot.add_child(CraftSkin.button("Continue", _enter_step, "CraftPrimaryButton", Vector2(180, UiTokens.CRAFT_CONTROL_HEIGHT)))
	_center_on_stage(card[0])


# --- Practice ---------------------------------------------------------------------------------

func _start_practice(recipe_id: StringName, step_id: StringName) -> void:
	_practice_step = [recipe_id, step_id]
	if plays_in_room:
		# The attic: close the menu and send the player to the station (Stalker, 2026-12-17).
		_clear_stage()
		_set_mode(Mode.HOME)
		_build_page()
		practice_ready.emit(recipe_id, step_id)
		return
	play_practice(recipe_id, step_id)


## Plays `step_id` of `recipe_id` as practice here (the room calls this when the station is
## clicked; off the room, Practice calls it at once).
func play_practice(recipe_id: StringName, step_id: StringName) -> void:
	_practice_step = [recipe_id, step_id]
	_clear_stage()
	_set_mode(Mode.PRACTICE)
	_title.text = "Practice: %s" % session.catalog.recipe(recipe_id).step(step_id).display_name
	_sync_title()
	_say("Practice: nothing is used up, recorded or paid.")
	var ctx := CraftBench.context(recipe_id, step_id, {"session": session})
	_open_minigame(ctx, _on_practice_finished.bind(ctx))


func _on_practice_finished(result: CraftMinigameResult, ctx: CraftMinigameContext) -> void:
	_clear_stage()
	var verdict := CraftBench.judge(session.rules, result)
	CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(verdict.grade).to_lower()))
	var card := _card()
	var box: VBoxContainer = card[1]
	var head := CraftSkin.hbox(UiTokens.SPACE_L)
	box.add_child(head)
	head.add_child(CraftSkin.grade_badge(verdict.grade, 64))
	head.add_child(CraftSkin.label("Practice %s: grade %s" % [ctx.step.display_name.to_lower(), CraftGrade.letter(verdict.grade)], "HeadingLabel"))
	if result.failed:
		box.add_child(CraftSkin.label(result.fail_text if result.fail_text != "" else "The step failed.", "CraftWarn", true))
	else:
		box.add_child(CraftSkin.label("Score %d: speed %d%%, precision %d%%, %s seconds." % [roundi(verdict.score),
			roundi(result.speed_score * 100.0), roundi(result.precision_score * 100.0), CraftSkin.num(snappedf(result.seconds, 0.1))], "CraftBody"))
	for note in result.notes:
		box.add_child(CraftSkin.label(note, "CraftDim", true))
	box.add_child(CraftSkin.label("Nothing was used up, recorded or paid.", "CraftDim"))
	var row := CraftSkin.hbox(UiTokens.SPACE_M)
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	row.add_child(CraftSkin.button("Again", _start_practice.bind(_practice_step[0], _practice_step[1]), "CraftSecondaryButton", Vector2(160, UiTokens.CRAFT_CONTROL_HEIGHT)))
	row.add_child(CraftSkin.button("Done", _close_practice, "CraftPrimaryButton", Vector2(160, UiTokens.CRAFT_CONTROL_HEIGHT)))
	_center_on_stage(card[0])


func _close_practice() -> void:
	_go_home()
	if plays_in_room:
		practice_closed.emit()


# --- Guide and speed --------------------------------------------------------------------------

func _open_guide() -> void:
	var recipe: CraftRecipe = run.recipe if run != null else session.catalog.recipe(selected_recipe)
	if recipe == null:
		return
	var chain: Array[CraftChainEntry] = run.entries if run != null else session.start_run(recipe.id).entries
	var lines: Array[String] = []
	if _minigame != null and is_instance_valid(_minigame):
		# The Guide pauses the minigame clock while it is open.
		_minigame.set_paused(true)
		lines = _minigame.guide_lines()
	_guide.show_guide(recipe, chain, session.rules, session.clock.speed, lines)
	_guide_layer.visible = true


func _close_guide() -> void:
	_guide_layer.visible = false
	if _minigame != null and is_instance_valid(_minigame):
		_minigame.set_paused(false)


func _on_speed_chosen(speed: float) -> void:
	CraftSettings.set_minigame_speed(speed)
	session.clock.speed = speed
	if _guide_layer.visible:
		_open_guide()
	elif mode == Mode.HOME:
		_go_home()
		if dev_drawer.visible:
			dev_drawer.rebuild.call_deferred()


## Picks up a minigame speed chosen in Settings > Accessibility while the game was paused.
func _on_pause_menu_closed() -> void:
	if session == null:
		return
	var speed := CraftSettings.minigame_speed(session.rules.speed)
	if not is_equal_approx(speed, session.clock.speed):
		_on_speed_chosen(speed)


# --- Assembly animation -----------------------------------------------------------------------

## Brief fit-and-wedge placeholder: a head sliding down onto a handle.
func _draw_stage() -> void:
	if not _assembling:
		return
	var c := _stage.size * 0.5
	var t := clampf(1.0 - _assemble_time / 0.8, 0.0, 1.0)
	_stage.draw_rect(Rect2(c + Vector2(-9, -105), Vector2(18, 255)), UiTokens.NOURISHMENT.darkened(0.2))
	var drop := lerpf(-225.0, -105.0, t * t)
	_stage.draw_rect(Rect2(c + Vector2(-105, drop - 21), Vector2(210, 42)), UiTokens.MIST.darkened(0.15))
	_stage.draw_string(UiTheme.heading_font(), c + Vector2(-200, 200), "Assembling...", HORIZONTAL_ALIGNMENT_CENTER, 400,
			UiTokens.FONT_SECTION, UiTokens.IVORY)
