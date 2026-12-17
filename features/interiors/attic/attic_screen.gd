class_name AtticScreen
extends Control
## Rascal's attic, the illustrated smithy, entered through the workshop door (the door with the
## anvil over it, beside his home). The view (InteriorView) does the light and the input; this
## screen decides what can be used when and runs the room's flow (Stalker, 2026-12-15):
##
##   ROOM       the default room: only the bed, the storage chest and the forge respond
##                bed      sleep at once (survival's home rest): fade to black and back
##                storage  home storage over the room (HomeStorageWindow; the caller opens it)
##                forge    the furnace: smithing mode, which disables the bed and storage
##   MENU       the Blacksmithing menu (the crafting screen's catalogue and recipe) is open over
##              the room; choosing what to make hands the run back here
##   WORK       a run in progress: the step strip across the top, the selector arrow over the
##              station for the next step, which alone responds; clicking it plays that step
##              (the crafting screen hosts the minigame, then hands back)
##   PRACTICE   Practice was chosen in the menu: the menu closes and the selector arrow points
##              at that step's station; clicking it plays the step as practice (Stalker,
##              2026-12-17)
##   PLAYING    a step's minigame is open over the room
##   FINISHED   the item is made (or the run failed): Continue crafting (MENU) or Exit (ROOM)
##   SLEEPING   the fade to black and back
##
## Esc: ROOM leaves through the door; WORK stops at a safe point (back to MENU), or warns while
## a melt is waiting; FINISHED is Exit; a flare in flight is cancelled first (InteriorView).
## The caller (CraftingFeature) owns the crafting session and the screens; this screen asks for
## them with signals.

## The chest was chosen: open home storage over the room.
signal storage_requested
## Show the Blacksmithing menu (the forge was chosen, Continue crafting, or a run stopped).
signal smithing_menu_requested
## The station for a hand-played step was clicked: play `run`'s current step.
signal play_requested(run: CraftRun)
## Esc in the room with nothing in flight: leave through the door.
signal leave_requested
## Back from smithing to the default room (Exit).
signal forge_exited
## The practice station was clicked: play `step_id` of `recipe_id` as practice.
signal practice_requested(recipe_id: StringName, step_id: StringName)

enum Stage { ROOM, SLEEPING, MENU, WORK, PLAYING, FINISHED, PRACTICE }

const DEF_PATH := "res://data/interiors/attic.tres"
## The furnace (hotspot &"smelting", the room's hearth) is the forge.
const FORGE := &"smelting"
## The objects that respond in the default room.
## The trapdoor (&"exit") leaves the attic (Stalker, 2026-12-17).
const ROOM_OBJECTS: Array[StringName] = [&"bed", &"storage", &"smelting", &"exit"]
## An eligible list that matches nothing: no object responds (menu, finished card).
const NOTHING: Array[StringName] = [&"-"]
## Destinations that open over the room rather than fading to dark.
const OVERLAY_DESTINATIONS := [&"storage", &"bed", &"smelting"]

## Day or night art. Kept between visits. There is no game clock yet, so N switches it (test).
static var variant_choice: StringName = &"day"

var view: InteriorView
var forge: AtticForgeOverlay
## Home storage over the room (N04). The caller opens it (it has the inventories).
var storage_window: HomeStorageWindow
## The survival feature (group &"player_stats"): the bed's rest and its preview.
var survival: Node
var stage: Stage = Stage.ROOM
## The run being made (WORK, PLAYING, FINISHED) and its session.
var run: CraftRun
var session: CraftSession
## The station hotspot the arrow points at (WORK).
var work_target: StringName = &""
## The last step's review (for the finished card).
var last_review: CraftStepReview
## The step being practised (PRACTICE): [recipe_id, step_id].
var practice_step: Array = []

var _hint: Label
var _sleep_fade: ColorRect
var _sleep_t := -1.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view = InteriorView.new()
	view.name = "View"
	add_child(view)
	_hint = Label.new()
	_hint.name = "Hint"
	# Plain Label (body size from the theme, so text scaling reaches it), over the art.
	_hint.modulate = Color(1, 1, 1, 0.85)
	_hint.add_theme_color_override("font_outline_color", UiTokens.INTERIOR_CAPTION_OUTLINE)
	_hint.add_theme_constant_override("outline_size", UiTokens.INTERIOR_HINT_OUTLINE_SIZE)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(UiTokens.SPACE_XXL, UiTokens.SPACE_XL)
	add_child(_hint)
	forge = AtticForgeOverlay.new()
	add_child(forge)
	storage_window = HomeStorageWindow.new()
	add_child(storage_window)
	_sleep_fade = ColorRect.new()
	_sleep_fade.name = "SleepFade"
	_sleep_fade.color = UiTokens.ATTIC_SLEEP_FADE
	_sleep_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sleep_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_fade.modulate.a = 0.0
	_sleep_fade.visible = false
	add_child(_sleep_fade)


func _ready() -> void:
	UiTheme.apply(self)
	view.setup(load(DEF_PATH) as InteriorDef, variant_choice)
	view.activation_started.connect(_on_activation_started)
	view.activated.connect(_on_activated)
	view.back_requested.connect(_on_back)
	view.target_changed.connect(func(_id: StringName) -> void: _refresh_captions())
	forge.repeat_pressed.connect(_on_repeat)
	forge.transmute_pressed.connect(_on_transmute)
	forge.stop_pressed.connect(stop_run)
	forge.give_up_pressed.connect(_on_give_up)
	forge.best_inputs_toggled.connect(func(on: bool) -> void:
		if run != null:
			run.use_best_inputs = on
			_show_work())
	forge.continue_pressed.connect(continue_crafting)
	forge.exit_pressed.connect(exit_forge)
	open_room()


# --- Stages -----------------------------------------------------------------------------------

## The default room: bed, storage and forge respond; nothing of smithing shows.
func open_room() -> void:
	stage = Stage.ROOM
	run = null
	work_target = &""
	forge.hide_all()
	view.eligible = ROOM_OBJECTS.duplicate()
	for id in OVERLAY_DESTINATIONS:
		view.transitions[id] = InteriorView.Transition.NONE
	view.caption_top = -1.0
	view.input_locked = false
	_hint.visible = true
	_hint.text = "Click the bed, the chest, the forge or the trapdoor  ·  arrows + Enter  ·  N: day / night (test)  ·  Esc: leave"
	_refresh_captions()


## Smithing mode with the Blacksmithing menu over the room: the bed and storage stop responding
## until Exit.
func enter_menu() -> void:
	stage = Stage.MENU
	run = null
	work_target = &""
	forge.hide_all()
	view.eligible = NOTHING.duplicate()
	view.input_locked = true
	_hint.visible = false


## A run was chosen in the menu: back to the room with the strip and the arrow.
func begin_work(p_run: CraftRun, p_session: CraftSession) -> void:
	run = p_run
	session = p_session
	last_review = null
	if run.is_finished():
		_show_finished()
		return
	_show_work()


## A step finished (played, repeated, transmuted, assembled or given up). Null: it could not
## start (the reason is in run.last_error).
func after_step(review: CraftStepReview) -> void:
	if run == null:
		return
	if review == null:
		forge.say(run.last_error if run.last_error != "" else "That step could not start.", true)
		_show_work()
		return
	last_review = review
	CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(review.grade).to_lower()))
	if review.new_record:
		CraftAudio.play(&"craft_record")
	var note := "%s: grade %s" % [review.step_name, CraftGrade.letter(review.grade)]
	if review.xp_gained > 0:
		note += ", +%d XP" % review.xp_gained
	if review.new_record:
		note += ", a new record"
	note += "."
	if run.carry_active:
		note += " The melt can't wait: on to the next step."
	forge.say(note, not review.passed())
	if run.is_finished():
		_show_finished()
	else:
		_show_work()


## The crafting screen is showing a step's minigame over the room.
func set_playing() -> void:
	stage = Stage.PLAYING
	view.input_locked = true


## Continue crafting: back to the Blacksmithing menu.
func continue_crafting() -> void:
	enter_menu()
	smithing_menu_requested.emit()


## Exit: back to the default room, bed and storage usable again.
func exit_forge() -> void:
	if stage == Stage.ROOM or stage == Stage.SLEEPING:
		return
	open_room()
	forge_exited.emit()


## Stops the run at a safe point (what was made is kept) and goes back to the menu. While a melt
## is waiting it only warns.
func stop_run() -> void:
	if run == null:
		return
	if not run.can_stop():
		forge.say("The melt can't wait: work the next step, or give up.", true)
		return
	run.stop()
	forge.say("Stopped. What you made so far is kept.")
	enter_menu()
	smithing_menu_requested.emit()


func _show_work() -> void:
	stage = Stage.WORK
	_hint.visible = false
	var e := run.current()
	work_target = hotspot_for(e.step) if e != null else &""
	view.eligible = [work_target] as Array[StringName]
	view.transitions[work_target] = InteriorView.Transition.FADE
	view.input_locked = false
	forge.show_strip(run, session.rules.grades)
	forge.show_step(run, station_name(work_target), session)
	view.caption_top = forge.strip_bottom() + UiTokens.ATTIC_STRIP_GAP
	_place_arrow()
	_refresh_captions()


## Practice was chosen in the menu: the menu closes and the arrow points at the step's station.
func begin_practice(p_session: CraftSession, recipe_id: StringName, step_id: StringName) -> void:
	session = p_session
	run = null
	var recipe := session.catalog.recipe(recipe_id) if session != null else null
	var step := recipe.step(step_id) if recipe != null else null
	if step == null:
		enter_menu()
		smithing_menu_requested.emit()
		return
	practice_step = [recipe_id, step_id]
	stage = Stage.PRACTICE
	forge.hide_all()
	work_target = hotspot_for(step)
	view.eligible = [work_target] as Array[StringName]
	view.transitions[work_target] = InteriorView.Transition.FADE
	view.caption_top = -1.0
	view.input_locked = false
	_hint.visible = true
	_hint.text = "Practice %s: click the %s  ·  nothing is used up  ·  Esc: back to the menu" % [step.display_name.to_lower(), station_name(work_target).to_lower()]
	_place_arrow()
	_refresh_captions()


func _show_finished() -> void:
	# "Up to 99 at once": the first was made by hand here; the rest come from its records now.
	run.finish_batch()
	stage = Stage.FINISHED
	work_target = &""
	view.eligible = NOTHING.duplicate()
	view.input_locked = true
	forge.show_strip(run, session.rules.grades)
	forge.show_finished(run, last_review)


func _place_arrow() -> void:
	if work_target == &"" or view.hit == null or not view.hit.has(work_target):
		forge.arrow.visible = false
		return
	forge.point_at(view.position + arrow_tip(work_target))


## Where the arrow's tip goes for `id` (view-local px): just above the object's top, over its
## centre, kept clear of the step strip.
func arrow_tip(id: StringName) -> Vector2:
	var b := view.hit.bounds(id)
	var c := view.hit.centre(id)
	var local := view.to_local_point(Vector2(c.x, b.position.y)) - Vector2(0, UiTokens.ATTIC_ARROW_GAP)
	local.y = maxf(local.y, forge.strip_bottom() + forge.arrow.reach())
	return local


## Which painted station plays a step: by operation for the quench barrel, otherwise by the
## step's station. The attic has no workbench: assembling, carving and pressing use the anvil
## and its stump.
static func hotspot_for(step: CraftStepDef) -> StringName:
	if step.operation == &"quench":
		return &"quenching"
	match step.station:
		&"furnace":
			return &"smelting"
		&"casting_bench":
			return &"casting"
	return &"forging"


## The station's name as the room's caption gives it.
func station_name(id: StringName) -> String:
	var h := view.def.hotspot(id) if view.def != null else null
	return h.label if h != null else String(id)


func _refresh_captions() -> void:
	var o := {}
	match stage:
		Stage.ROOM, Stage.SLEEPING:
			o[FORGE] = ["Forge", "Blacksmithing: choose what to make"]
			o[&"storage"] = ["Chest", "Storage: no weight limit"]
			o[&"bed"] = ["Bed", _bed_hint()]
		Stage.WORK:
			var e := run.current() if run != null else null
			if e != null and work_target != &"":
				o[work_target] = [station_name(work_target), "Next: %s" % e.step.display_name]
		Stage.PRACTICE:
			if work_target != &"" and session != null and practice_step.size() == 2:
				var st := session.catalog.recipe(practice_step[0]).step(practice_step[1])
				o[work_target] = [station_name(work_target), "Practice: %s" % st.display_name]
	view.caption_overrides = o
	view.refresh_caption()


## The bed's caption hint: sleep, with what it will restore (survival's own preview).
func _bed_hint() -> String:
	var stats: PlayerStats = survival.get(&"stats") if survival != null else null
	if stats == null:
		return "Sleep"
	var after := stats.home_rest_preview()
	return "Sleep: health %d → %d, mana %d → %d" % [ceili(stats.health - 0.0001), ceili(float(after.health) - 0.0001),
		ceili(stats.mana - 0.0001), ceili(float(after.mana) - 0.0001)]


## True while something holds the room's input (a fade, a screen or a card over it).
func overlay_open() -> bool:
	return storage_window.visible or stage in [Stage.SLEEPING, Stage.MENU, Stage.PLAYING, Stage.FINISHED]


# --- The view's choices -----------------------------------------------------------------------

func _on_activation_started(id: StringName) -> void:
	if stage != Stage.WORK or id != work_target or run == null:
		return
	# A step that will not open the minigame (assembly, or refused) does not fade the room.
	var e := run.current()
	var plays: bool = e != null and not e.step.automatic and run.manual_option().ok
	view.transitions[id] = InteriorView.Transition.FADE if plays else InteriorView.Transition.NONE


func _on_activated(id: StringName) -> void:
	match stage:
		Stage.ROOM:
			match id:
				&"bed":
					sleep()
				&"storage":
					storage_requested.emit()
				FORGE:
					continue_crafting()
				&"exit":
					leave_requested.emit()
		Stage.WORK:
			if id == work_target:
				_use_station()
		Stage.PRACTICE:
			if id == work_target and practice_step.size() == 2:
				_hint.visible = false
				set_playing()
				practice_requested.emit(practice_step[0], practice_step[1])


## The arrow's station was clicked: play the step (or fit it together).
func _use_station() -> void:
	var e := run.current()
	if e == null:
		return
	if e.step.automatic:
		var auto := run.automatic_option()
		if not auto.ok:
			forge.say(auto.reason, true)
			return
		CraftAudio.play(&"craft_assemble")
		after_step(run.run_automatic())
		return
	var manual := run.manual_option()
	if not manual.ok:
		forge.say(manual.reason, true)
		return
	set_playing()
	play_requested.emit(run)


func _on_repeat() -> void:
	var record := run.best_usable_record() if run != null else null
	if record == null:
		return
	var review := run.repeat(record)
	if review == null:
		forge.say(run.last_error, true)
		_show_work()
		return
	after_step(review)


func _on_transmute() -> void:
	if run == null:
		return
	var review := run.transmute()
	if review == null:
		forge.say(run.last_error, true)
		_show_work()
		return
	CraftAudio.play(&"craft_transmute")
	after_step(review)


func _on_give_up() -> void:
	if run == null:
		return
	var review := run.abandon()
	if review != null:
		after_step(review)
	else:
		continue_crafting()


func _on_back() -> void:
	match stage:
		Stage.ROOM:
			leave_requested.emit()
		Stage.WORK:
			stop_run()
		Stage.PRACTICE:
			continue_crafting()
		Stage.FINISHED:
			exit_forge()


# --- Sleeping ---------------------------------------------------------------------------------

## Sleeps in the bed: fade to black, survival's home rest at the darkest point, fade back.
func sleep() -> void:
	if stage != Stage.ROOM:
		return
	stage = Stage.SLEEPING
	view.input_locked = true
	_sleep_t = 0.0
	_sleep_fade.visible = true
	_sleep_fade.modulate.a = 0.0
	_hint.visible = false


## Fade out, hold, fade in (seconds). Reduced effects: short, but still dark and back.
func sleep_lengths() -> Vector3:
	if view.reduced_effects():
		var r := UiTokens.ATTIC_SLEEP_REDUCED_SECONDS
		return Vector3(r, r * 2.0, r)
	return Vector3(UiTokens.ATTIC_SLEEP_FADE_SECONDS, UiTokens.ATTIC_SLEEP_HOLD_SECONDS, UiTokens.ATTIC_SLEEP_FADE_SECONDS)


## Moves the sleep fade on by `delta` (also called by _process).
func advance_sleep(delta: float) -> void:
	if stage != Stage.SLEEPING or _sleep_t < 0.0:
		return
	var l := sleep_lengths()
	var before := _sleep_t
	_sleep_t += delta
	if before < l.x and _sleep_t >= l.x:
		_rest()
	if _sleep_t < l.x:
		_sleep_fade.modulate.a = _sleep_t / maxf(l.x, 0.001)
	elif _sleep_t < l.x + l.y:
		_sleep_fade.modulate.a = 1.0
	else:
		_sleep_fade.modulate.a = 1.0 - clampf((_sleep_t - l.x - l.y) / maxf(l.z, 0.001), 0.0, 1.0)
	if _sleep_t >= l.x + l.y + l.z:
		_sleep_t = -1.0
		_sleep_fade.visible = false
		open_room()


func _rest() -> void:
	if survival != null and survival.has_method(&"rest_at_home"):
		# Survival's own HUD line says what the rest did (rest_message).
		survival.rest_at_home()
	else:
		forge.say("You slept.")


## Darkness of the sleep fade, 0..1 (tests).
func sleep_darkness() -> float:
	return _sleep_fade.modulate.a if _sleep_fade.visible else 0.0


func _process(delta: float) -> void:
	advance_sleep(delta)
	if (stage == Stage.WORK or stage == Stage.PRACTICE) and forge.arrow.visible:
		_place_arrow()


# --- Home storage, day and night ----------------------------------------------------------------

## Home storage over the room: the pack beside storage (the workshop rack).
func open_storage(inventory: Inventory, rack: Inventory, load: CarryLoad = null) -> void:
	storage_window.open(inventory, rack, load)


func set_variant(v: StringName) -> void:
	variant_choice = v
	view.set_variant(v)
	if stage == Stage.WORK or stage == Stage.PRACTICE:
		_place_arrow()


func toggle_variant() -> void:
	set_variant(&"night" if view.variant == &"day" else &"day")


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or view.input_locked or overlay_open():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_N:
		toggle_variant()
		get_viewport().set_input_as_handled()
