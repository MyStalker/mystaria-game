class_name CraftMinigame
extends Control
## Base class for every crafting minigame. Extend it, override _start() and _tick(dt), and call
## complete() or fail() when the step ends. Full contract with a worked example:
## features/crafting/MINIGAME_INTERFACE.md.
##
## The crafting core adds the scene to the screen, calls begin(context) once and waits for
## `finished`. The minigame never works out a grade, XP or a record, and never lowers a score
## because of a tool's grade: tools only change how hard it is to play cleanly.

## Emitted exactly once, by complete(), fail() or suspend().
signal finished(result: CraftMinigameResult)
## A tool copy just broke (wear_tool()). The minigame stops that tool's interaction; the tool tray
## offers the spares.
signal tool_broken(role: StringName)
## The tool in a role was swapped for another copy.
signal tool_swapped(role: StringName)

var context: CraftMinigameContext
var result: CraftMinigameResult
## True between begin() and complete()/fail().
var running: bool = false
## Tests and scripted players set this and drive the minigame with advance(real_seconds).
var manual_ticking: bool = false

var _start_elapsed: float = 0.0
## Minigame seconds spent on this step in earlier sittings (a resumed workpiece).
var _prior_seconds: float = 0.0


# --- For subclasses to override ----------------------------------------------------------------

## Called once when the step begins. Read `context` here and set up the simulation.
func _start() -> void:
	pass


## Called every frame while running, with `dt` in minigame seconds (already scaled by the speed
## slider; never called while the Guide has paused the clock). Run ALL timing from this.
func _tick(_dt: float) -> void:
	pass


## Extra lines for the Guide card while this minigame is open (controls, bands, tips).
func _guide_lines() -> Array[String]:
	return []


## True if this minigame can put its work down part-way and pick it up later. Minigames that
## work molten or glowing metal return false (the heat would be lost).
func _supports_suspend() -> bool:
	return false


## A snapshot of the work for CraftWorkpiece.state: whatever _restore_state() needs to rebuild
## the workpiece exactly (shape, removed material, powder heights, mistakes). Plain values only.
func _save_state() -> Dictionary:
	return {}


## Rebuilds the work from a snapshot. Called once, right after _start(), when resuming.
func _restore_state(_state: Dictionary) -> void:
	pass


# --- Called by the crafting core (and tests) ---------------------------------------------------

func begin(p_context: CraftMinigameContext) -> void:
	context = p_context
	result = CraftMinigameResult.new()
	_start_elapsed = context.clock.elapsed
	running = true
	CraftAudio.register_cues("res://features/crafting/audio/cues/")
	if context.workpiece != null:
		_prior_seconds = context.workpiece.seconds
	_start()
	if context.workpiece != null and not context.workpiece.state.is_empty():
		_restore_state(context.workpiece.state)


func _process(delta: float) -> void:
	if running and not manual_ticking:
		advance(delta)


## Moves the minigame on by `real_delta` real seconds. Scripted players call this directly.
func advance(real_delta: float) -> void:
	if not running:
		return
	var dt := context.clock.advance(real_delta)
	if dt <= 0.0:
		return
	context.stamina.regen(dt)
	_tick(dt)
	if running and elapsed() > context.timeout_seconds:
		fail(&"timeout", "It took too long.")


func set_paused(paused: bool) -> void:
	if context != null:
		context.clock.paused = paused


func is_paused() -> bool:
	return context != null and context.clock.paused


## True while the minigame should react to the player (running and not paused).
func accepting_input() -> bool:
	return running and not is_paused()


func guide_lines() -> Array[String]:
	return _guide_lines()


# --- Helpers for subclasses -------------------------------------------------------------------

## Minigame seconds since the step began.
func elapsed() -> float:
	return context.clock.elapsed - _start_elapsed + _prior_seconds


func supports_suspend() -> bool:
	return _supports_suspend()


## Speed score right now: par time / time taken, capped at 1.
func speed_score_now() -> float:
	var t := elapsed()
	return 1.0 if t <= context.par_seconds else context.par_seconds / t


## Spends working stamina for an action (the pool first, real mana when it is empty). Returns
## false, spending nothing, when neither can pay: skip the action and let the player wait.
func spend_stamina(amount: float) -> bool:
	if context.practice:
		return true
	var paid := context.stamina.spend(amount)
	if not paid.ok:
		return false
	result.stamina_spent += paid.from_pool
	result.mana_spent += paid.from_mana
	return true


## spend_stamina() for a named cost from stamina.tres: spend_stamina_for(&"bellows_pump").
func spend_stamina_for(action: StringName, multiplier: float = 1.0) -> bool:
	return spend_stamina(context.stamina_cost(action) * multiplier)


## How many of an extra item Rascal has to hand (coal for the fire, oil).
func consumable_count(item_id: StringName) -> int:
	if context.practice or context.store == null:
		return 999 if context.practice else 0
	return context.store.count(item_id)


## Uses up `qty` of an extra item (from Rascal's pack, then the workshop's storage) and notes it
## for the record. Returns false, taking nothing, if he has too few.
func use_consumable(item_id: StringName, qty: int = 1) -> bool:
	if not context.practice:
		if context.store == null or not context.store.take(item_id, qty).ok:
			return false
	result.consumables[item_id] = result.consumables.get(item_id, 0) + qty
	return true


## Overrides the score weights for this minigame (casting: 0.4 speed, 0.6 precision).
func set_score_weights(speed_weight: float, precision_weight: float) -> void:
	result.speed_weight = speed_weight
	result.precision_weight = precision_weight


## Adds a line to the quality review ("Time near the ideal heat: 82%").
func add_note(text: String) -> void:
	result.notes.append(text)


## Ends the step with a result. `precision` is 0 to 1. Leave `speed` out to use the clock
## (par time / time taken); pass it only if the minigame measures speed its own way.
func complete(precision: float, speed: float = -1.0) -> void:
	if not running:
		return
	result.precision_score = clampf(precision, 0.0, 1.0)
	result.speed_score = clampf(speed, 0.0, 1.0) if speed >= 0.0 else speed_score_now()
	_finish()


## Ends the step as an F. `reason` is a short machine name, `text` one plain sentence.
func fail(reason: StringName, text: String = "") -> void:
	if not running:
		return
	result.failed = true
	result.fail_reason = reason
	result.fail_text = text
	_finish()


## Puts the work down part-way (needs _supports_suspend()). The workpiece, its consumed inputs and
## everything _save_state() returns are kept; the step can be resumed later without losing work.
## `stage` and `progress` (0 to 1) label it in the unfinished-work list.
func suspend(stage: String = "", progress: float = 0.0, precision_so_far: float = -1.0) -> void:
	if not running or not _supports_suspend():
		return
	result.suspended = true
	result.state = _save_state()
	result.stage = stage
	result.progress = clampf(progress, 0.0, 1.0)
	result.precision_so_far = precision_so_far
	_finish()


# --- Tool wear ----------------------------------------------------------------------------------

## Wears the tool in `role` by `units` (before the workpiece's wear table, which this applies).
## On the copy breaking: plays craft_tool_break, emits tool_broken and returns true. The minigame
## must then stop that tool's interaction (keep the workpiece) until a spare is swapped in.
func wear_tool(role: StringName, units: float) -> bool:
	var r := context.charge_wear(role, units)
	if r.just_broke:
		play_sound(&"craft_tool_break")
		add_note("%s broke." % context.implement(role).describe())
		tool_broken.emit(role)
	return r.broken


## One ordinary action's wear for `role` (tools.tres wear_per_action). For minigames that cannot
## stop mid-step (hot metal): when the copy breaks, a working spare of the same design is taken in
## hand automatically. Returns true if the role has no working copy left.
func wear_action(role: StringName, multiplier: float = 1.0) -> bool:
	if context.rules == null or not context.has_implement(role):
		return false
	var per: float = context.rules.tools.wear_per_action.get(role, 0.0)
	if per <= 0.0:
		return false
	if not wear_tool(role, per * multiplier):
		return false
	if context.swap_to_spare(role):
		tool_swapped.emit(role)
		return false
	return true


## Takes another copy in hand (from the tool tray). Returns true on success.
func swap_tool(role: StringName, item_id: StringName, grade: int, index: int) -> bool:
	if context.swap_tool(role, item_id, grade, index):
		play_sound(&"craft_tool_swap")
		tool_swapped.emit(role)
		return true
	return false


## Plays a placeholder sound by cue id through the Audio autoload. Unknown cues are ignored, so
## a minigame can be written before its sounds exist. Register a folder of cues once with
## CraftAudio.register_cues("res://features/crafting/minigames/<name>/cues/").
func play_sound(cue_id: StringName) -> void:
	CraftAudio.play(cue_id)


## Plays an impact cue pitched for the workpiece material (deeper on heavy Adamantite).
func play_impact(cue_id: StringName) -> void:
	CraftAudio.play(cue_id, context.material.impact_pitch if context != null and context.material != null else 1.0)


## True for a fresh press of the Space bar (there is no shared input action for it).
static func is_space_press(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and not event.echo \
			and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE)


func _finish() -> void:
	running = false
	result.seconds = elapsed()
	finished.emit(result)
