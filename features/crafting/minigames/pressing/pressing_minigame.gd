class_name PressingMinigame
extends CraftMinigame
## Powder pressing (smithing expansion section 7): crush tungsten ore into powder, spread it
## evenly in the die, and press it into compacts.
##
##   Click the ore bin, then the die   load: tip a lump of ore in where you click
##   Shift + hold left click           hammer: hold to wind it back (it pulls back further the
##                                     longer you hold, up to full; holding longer costs
##                                     nothing), let go to swing. It lands a moment later where
##                                     it was aimed when you let go. Weak swings do much less:
##                                     work = charge ^ power_exponent. Big lumps chip, then crack
##                                     into smaller pieces and powder; small ones crush at once.
##   Hold left click in the die        brush (or right click anywhere in the die): sweeps the way
##                                     the mouse last moved and pushes the powder it touches
##                                     along; hold it at the level you want to screed it flat.
##                                     Light lumps are shoved; heavy ones stop it.
##   Space                             press: the punch comes down and shows how even the powder
##                                     is and where lumps are left. Crush, brush and press again
##                                     as often as you like.
##   "Take out the compact"            finish, graded on the last press
##   "Put it down"                     keep the work as unfinished and come back to it later
##
## The tool tray (top right) shows the hammer and brush in hand, their durability and every
## spare; click a role's name to make it the left-click tool, click a copy to take it in hand.
##
## Score: precision = evenness of the last press (columns within a grain of the average are
## perfect; past that, the average shortfall or excess as a share of the average height, plus a
## penalty for ore still in lumps). Speed = par / time, with par scaled by the batch size, so a
## big batch (armour) needs more work but is not graded down for its bulk. Evenness weighs most.
##
## The powder is the smelting fire bed's simulation (PressingTray extends SmeltingFirebox); the
## hammer is the shared hold-to-charge swing (CraftHammerCharge, no-overcharge mode, with a swing
## on the clock) drawn by CraftHammerView. All timing runs on the dt given to _tick(). Numbers:
## res://data/config/crafting/pressing.tres.

## A strike has landed (the end of the swing): the tray's hit report plus charge, in_sweet (a full
## charge) and point.
signal strike_landed(hit: Dictionary)

const CUE_DIR := "res://features/crafting/minigames/pressing/cues/"

var cfg: PressingConfig
var tray: PressingTray
var hammer := CraftHammerCharge.new()

# --- Batch -------------------------------------------------------------------------------------

## Batch units of this step (step params batch_units).
var batch_units: float = 4.0
## Ore lumps still in the bin (ore units each).
var bin: Array[float] = []
## Lumps the batch started with.
var lumps_total: int = 0
## Ore in the hand, picked from the bin, waiting to be tipped into the die (0 = empty hand).
var in_hand: float = 0.0
## Par for this batch: par_seconds_per_unit x batch units.
var batch_par: float = 60.0

# --- Tools -------------------------------------------------------------------------------------

## The left-click tool when Shift is not held: &"brush" or &"hammer" (picked in the tool tray).
var active_tool: StringName = &"brush"
## Where the hammer is aimed (tray units).
var aim_point := Vector2.ZERO
var brushing: bool = false
var brush_anchor := Vector2.ZERO
var brush_facing: float = 1.0
var brush_phase: float = 0.0
## Reach of one brush stroke with this brush (brush_reach x brush power).
var brush_reach: float = 12.0
## Grains one brush stroke carries with this brush (brush_carry_grains x brush power).
var brush_carry: float = 24.0
## Drift of the hammer head with this hammer (hammer_sway_max x hammer sway).
var hammer_drift: float = 0.0
## Bob of the bristles with this brush (brush_bob_max x brush sway).
var brush_bob: float = 0.0

# --- Press -------------------------------------------------------------------------------------

## -1 when the press is up; 0 to 1 through one press.
var press_t: float = -1.0
## Where the punch face stopped on the last press (tray units).
var press_stop_y: float = 0.0
## The reading of the last press (PressingTray.report()), empty before the first.
var last_press: Dictionary = {}
## True while nothing has changed since the last press (the compact can be taken out).
var press_fresh: bool = false
var presses: int = 0

# --- Bookkeeping -------------------------------------------------------------------------------

## Strikes landed, and how many of them at a full charge.
var swings: int = 0
var sweet_swings: int = 0
## The last strike that landed ({} before the first).
var last_strike: Dictionary = {}
var strokes: int = 0
var message: String = ""
var message_left: float = 0.0

var _press_revision: int = -1
var _phys_accum: float = 0.0
var _bob_phase: float = 0.0
var _drift_phase: float = 0.0
var _rng := RandomNumberGenerator.new()
var _view: PressingView
var _tool_tray: CraftToolTray


func _start() -> void:
	cfg = context.config as PressingConfig
	if cfg == null:
		push_warning("Pressing: context.config is not a PressingConfig; using defaults")
		cfg = PressingConfig.new()
	if cfg.tray == null:
		cfg.tray = SmeltingConfig.new()
	_rng.seed = context.rng_seed
	batch_units = float(context.step.params.get("batch_units", 4)) if context.step else 4.0
	batch_par = cfg.par_seconds_per_unit * batch_units
	set_score_weights(cfg.speed_weight, cfg.precision_weight)

	var hammer_imp := context.implement(&"hammer")
	var brush_imp := context.implement(&"brush")
	# Grade only makes play harder; nothing below touches a score.
	# No overcharge here (Stalker, Dec 15): hold to full and keep it there; weak swings do much
	# less. With no sweet spot left to narrow, the hammer's precision no longer enters pressing
	# (its power and sway still do).
	hammer.no_overcharge = true
	hammer.power_exponent = cfg.power_exponent
	hammer.swing_seconds = cfg.swing_seconds
	hammer.fill_seconds = cfg.charge_fill_seconds
	brush_reach = cfg.brush_reach * brush_imp.power
	brush_carry = cfg.brush_carry_grains * brush_imp.power
	brush_bob = cfg.brush_bob_max * brush_imp.sway
	hammer_drift = cfg.hammer_sway_max * hammer_imp.sway
	_bob_phase = _rng.randf() * TAU
	_drift_phase = _rng.randf() * TAU

	var ore := batch_units * cfg.ore_per_batch_unit
	var expected_fill := ore / maxf(cfg.tray.powder_fuel_per_grain, 0.0001) / maxf(cfg.tray.dust_columns, 4) * cfg.tray.grain_height
	tray = PressingTray.new(cfg, context.rng_seed + 7, expected_fill + cfg.die_headroom)
	tray.brush_push_max_fuel = cfg.brush_push_max_size
	_fill_bin(ore)
	aim_point = Vector2(tray.width * 0.5, tray.height * 0.5)

	CraftAudio.register_cues(CUE_DIR)
	tool_broken.connect(_on_tool_broken)
	_build_view()


func _supports_suspend() -> bool:
	return true


func _guide_lines() -> Array[String]:
	return [
		"Click the ore bin to pick up a lump, then click over the die to tip it in. This batch is %d units of ore in %d lumps." % [roundi(batch_units * cfg.ore_per_batch_unit), lumps_total],
		"Hold Shift and hold left click to wind the hammer back; let go to swing it down where it is aimed. Hold until it is fully back (the meter turns gold) for a full blow: holding longer costs nothing, but a weak swing does much less. Big lumps chip, then crack into smaller pieces; small pieces crush to powder in one strike.",
		"Hold left click in the die (or right click) to brush. Move the mouse left or right to sweep that way. The brush pushes the powder it touches ahead of it and drops it in the low places it passes: hold it at the level you want and sweep across.",
		"Heavy lumps stop the brush. Crush them first.",
		"Space presses. The press shows how even the powder is, column by column, and marks any lumps. Crush, brush and press again as often as you like.",
		"Take the compact out when you are happy: it is graded on the last press. Evenness counts most (%d%%), then time against par %d s for this batch." % [roundi(cfg.precision_weight * 100.0 / maxf(cfg.speed_weight + cfg.precision_weight, 0.001)), roundi(batch_par)],
		"Click a tool's name in the tool tray to make it the left-click tool. If a tool breaks, click a spare. With none left, Put it down keeps the work for later.",
	]


# --- Player actions. Input handlers and scripted players call only these. ----------------------

## Takes a lump from the bin into the hand. False if the bin is empty or the hand is full.
func pick_ore() -> bool:
	if not _ready_for_action():
		return false
	if in_hand > 0.0:
		_say("You are already holding a lump: click over the die to tip it in.")
		return false
	if bin.is_empty():
		_say("All the ore is in the die.")
		return false
	in_hand = bin.pop_back()
	play_sound(&"press_pick")
	return true


## Tips the lump in hand into the die at x (tray units).
func drop_ore(x: float) -> bool:
	if not _ready_for_action():
		return false
	if in_hand <= 0.0:
		return false
	var r := SmeltingFirebox.radius_for(in_hand, cfg.tray.coal_radius_per_lump)
	tray.load_lump(clampf(x, r, tray.width - r), in_hand)
	in_hand = 0.0
	play_impact(&"press_drop")
	return true


## Starts winding the hammer back, aimed at `point` (tray units). False if the hammer is broken
## or still swinging.
func start_charge(point: Vector2) -> bool:
	if not _ready_for_action() or hammer.charging:
		return false
	if context.tool_broken(&"hammer"):
		_say("The hammer is broken: pick a spare in the tool tray.")
		play_sound(&"press_refused")
		return false
	stop_brush()
	aim(point)
	hammer.hold()
	return true


func aim(point: Vector2) -> void:
	aim_point = _clamp_to_tray(point)


func cancel_charge() -> void:
	hammer.cancel()


## Lets the hammer go: it swings down and the strike lands swing_seconds later, where it was aimed
## (plus the head's drift) at this moment. Returns the swing ({charge, in_sweet, power, point}),
## or {} if nothing was swung. The strike itself comes with strike_landed / last_strike.
func release_strike() -> Dictionary:
	if not hammer.charging:
		return {}
	if not accepting_input() or press_t >= 0.0:
		hammer.cancel()
		return {}
	if not spend_stamina_for(&"crush_strike"):
		hammer.cancel()
		_say_tired()
		return {}
	var swing := hammer.release()
	# The aim is locked as the hammer comes down (the dictionary is the blow in flight).
	swing["point"] = _clamp_to_tray(aim_point + drift_offset() + swing.shake)
	if not hammer.swinging:
		_land(swing)
	return swing


## The end of the swing: the strike lands. Returns the tray's hit report plus charge and in_sweet.
func _land(swing: Dictionary) -> Dictionary:
	swings += 1
	if swing.in_sweet:
		sweet_swings += 1
	var point: Vector2 = swing.point
	var work: float = cfg.strike_work * context.power(&"hammer") * swing.power
	var hit := tray.strike(point, work)
	hit["charge"] = swing.charge
	hit["in_sweet"] = swing.in_sweet
	hit["point"] = point
	if hit.hit == 0:
		play_sound(&"press_thud")
	elif hit.shattered > 0:
		play_impact(&"press_crack")
	else:
		play_impact(&"press_chip")
	if _view:
		_view.flash_strike(point, hit.hit > 0)
	_wear(&"hammer")
	last_strike = hit
	strike_landed.emit(hit)
	return hit


## Puts the brush down at `pos` (tray units). It sweeps while held, the way the mouse last moved.
func start_brush(pos: Vector2) -> bool:
	if not _ready_for_action() or brushing:
		return false
	if context.tool_broken(&"brush"):
		_say("The brush is worn out: pick a spare in the tool tray.")
		play_sound(&"press_refused")
		return false
	if not spend_stamina_for(&"brush_stroke"):
		_say_tired()
		return false
	hammer.cancel()
	brushing = true
	brush_anchor = _clamp_to_tray(pos)
	brush_facing = 1.0 if brush_anchor.x < tray.width * 0.5 else -1.0
	brush_phase = 0.0
	tray.brush_carry_left = brush_carry
	strokes += 1
	play_sound(&"press_brush")
	return true


## Moves the held brush. Moving left turns it to sweep left; moving right, right.
func move_brush(pos: Vector2) -> void:
	if not brushing:
		return
	var p := _clamp_to_tray(pos)
	if absf(p.x - brush_anchor.x) > 0.25:
		brush_facing = signf(p.x - brush_anchor.x)
	brush_anchor = p


func stop_brush() -> void:
	brushing = false
	if tray:
		tray.brush_active = false


## Space: brings the press down. False while it is already moving, before all the ore is in, or
## without stamina.
func compress() -> bool:
	if not _ready_for_action():
		return false
	if not bin.is_empty() or in_hand > 0.0:
		_say("Load all the ore first (%d lumps left)." % (bin.size() + (1 if in_hand > 0.0 else 0)))
		play_sound(&"press_refused")
		return false
	if not spend_stamina_for(&"press_compress"):
		_say_tired()
		return false
	stop_brush()
	hammer.cancel()
	press_t = 0.0
	play_sound(&"press_screw")
	return true


## Takes the compact out and ends the step, graded on the last press. Only while nothing has
## changed since that press.
func take_out() -> bool:
	if not _ready_for_action():
		return false
	if presses == 0:
		_say("Press it first (Space).")
		play_sound(&"press_refused")
		return false
	if not press_fresh:
		_say("You changed it since the last press: press again (Space).")
		play_sound(&"press_refused")
		return false
	var prec: float = last_press.evenness
	add_note("Evenness at the last press: %d%%" % roundi(prec * 100.0))
	if last_press.coarse > 0.0005:
		add_note("Ore left in lumps: %d%%" % roundi(last_press.coarse * 100.0))
	add_note("Presses: %d. Hammer strikes: %d (%d at full charge)." % [presses, swings, sweet_swings])
	add_note("Batch: %d units, par %d s." % [roundi(batch_units), roundi(batch_par)])
	play_sound(&"press_done")
	complete(prec, minf(1.0, batch_par / maxf(elapsed(), 0.001)))
	if _view:
		_view.queue_redraw()
	return true


## Puts the work down: the die, the lumps, the bin and the last press are kept as unfinished
## work and come back exactly as they were.
func put_down() -> bool:
	if not running or press_t >= 0.0 or hammer.swinging:
		return false
	stop_brush()
	hammer.cancel()
	suspend(stage_name(), progress_share(), last_press.get("evenness", -1.0) if press_fresh else -1.0)
	return true


# --- Readouts (view, scripted players, tests) ---------------------------------------------------

func pressing() -> bool:
	return press_t >= 0.0


## Share of the ore that is powder, 0 to 1.
func crushed_share() -> float:
	var total := batch_units * cfg.ore_per_batch_unit
	return clampf(tray.powder_ore() / maxf(total, 0.0001), 0.0, 1.0)


func stage_name() -> String:
	if not bin.is_empty() or in_hand > 0.0:
		return "Loading the ore"
	if tray.pieces.size() > 0:
		return "Crushing"
	if presses == 0:
		return "Spreading the powder"
	return "Pressed (%d%% even)" % roundi(last_press.evenness * 100.0)


func progress_share() -> float:
	var loaded := 1.0 - float(bin.size()) / maxf(lumps_total, 1)
	var p := 0.2 * loaded + 0.5 * crushed_share()
	if presses > 0:
		p += 0.3 * float(last_press.evenness)
	return clampf(p, 0.0, 1.0)


## The bristle head right now (tray units): forward stroke down, the lift back up, plus the bob.
func brush_head() -> Rect2:
	var fwd := cfg.brush_forward_share
	var half := brush_reach * 0.5
	var off: float
	var lift := 0.0
	if brush_phase < fwd:
		off = lerpf(-half, half, brush_phase / fwd)
	else:
		off = lerpf(half, -half, (brush_phase - fwd) / maxf(1.0 - fwd, 0.001))
		lift = cfg.brush_height * 1.5
	var w := cfg.brush_width
	var h := cfg.brush_height
	var cx := clampf(brush_anchor.x + off * brush_facing, w * 0.5, tray.width - w * 0.5)
	var cy := clampf(brush_anchor.y - lift + bob_offset(), h * 0.5, tray.height - h * 0.5)
	return Rect2(cx - w * 0.5, cy - h * 0.5, w, h)


func brush_down() -> bool:
	return brushing and brush_phase < cfg.brush_forward_share


## Where the bristles have bobbed to right now (tray units, + is down). 0 with the best brush.
func bob_offset(at: float = -1.0) -> float:
	if brush_bob <= 0.0 or cfg.brush_bob_period_seconds <= 0.0:
		return 0.0
	var t := elapsed() if at < 0.0 else at
	return sin(TAU * t / cfg.brush_bob_period_seconds + _bob_phase) * brush_bob


## Where the hammer head has drifted from the mouse right now (tray units). Zero with the best
## hammer. The strike lands at the aim plus this (plus any overcharge shake).
func drift_offset(at: float = -1.0) -> Vector2:
	if hammer_drift <= 0.0 or cfg.hammer_sway_period_seconds <= 0.0:
		return Vector2.ZERO
	var t := elapsed() if at < 0.0 else at
	return Vector2(sin(TAU * t / cfg.hammer_sway_period_seconds + _drift_phase) * hammer_drift, 0.0)


## True once every lump has come to rest.
func settled() -> bool:
	for p in tray.pieces:
		if p.vel.length() > 2.0 or not p.on_floor:
			return false
	return tray.falling.is_empty()


## Score so far, for the live readout: what taking the compact out now would give.
func evenness_now() -> float:
	return float(last_press.get("evenness", 0.0))


# --- Simulation --------------------------------------------------------------------------------

func _tick(dt: float) -> void:
	message_left = maxf(0.0, message_left - dt)
	var landed := hammer.tick(dt, _rng)
	if not landed.is_empty():
		_land(landed)
	_tick_brush(dt)
	_tick_press(dt)
	var h := 1.0 / maxf(cfg.physics_steps_per_second, 1.0)
	_phys_accum += dt
	while _phys_accum >= h:
		_phys_accum -= h
		tray.step(h)
		for p in tray.pieces:
			if p.brushed:
				tray.revision += 1
				break
	if press_fresh and tray.revision != _press_revision:
		press_fresh = false
	if _view:
		_view.queue_redraw()


func _tick_brush(dt: float) -> void:
	tray.brush_active = false
	if not brushing:
		return
	var stopped := (tray.brush_blocked or tray.brush_jammed) and brush_down()
	if not stopped:
		brush_phase += dt / maxf(cfg.brush_stroke_seconds, 0.01)
	if brush_phase >= 1.0:
		brush_phase = fmod(brush_phase, 1.0)
		if _wear(&"brush"):
			stop_brush()
			return
		if not spend_stamina_for(&"brush_stroke"):
			_say_tired()
			stop_brush()
			return
		strokes += 1
		tray.brush_carry_left = brush_carry
	tray.brush_active = brush_down()
	tray.brush_rect = brush_head()
	tray.brush_facing = brush_facing


func _tick_press(dt: float) -> void:
	if press_t < 0.0:
		return
	var before := press_t
	press_t += dt / maxf(cfg.compress_seconds, 0.01)
	if before < cfg.compress_down_share and press_t >= cfg.compress_down_share:
		_take_reading()
	if press_t >= 1.0:
		press_t = -1.0


func _take_reading() -> void:
	press_stop_y = tray.top_between(0.0, tray.width)
	last_press = tray.report()
	presses += 1
	_press_revision = tray.revision
	press_fresh = true
	play_impact(&"press_thunk")
	if last_press.coarse > 0.0005:
		_say("The press shows lumps that were not crushed (marked red).")


func _fill_bin(ore: float) -> void:
	bin.clear()
	var whole := int(ceil(ore - 0.0001))
	for i in whole:
		var unit := minf(1.0, ore - i)
		var n := maxi(1, cfg.lumps_per_ore)
		var sizes: Array[float] = []
		var sum := 0.0
		for k in n:
			var s := _rng.randf_range(cfg.lump_size_min, cfg.lump_size_max)
			sizes.append(s)
			sum += s
		for s in sizes:
			bin.append(unit * s / sum)
	lumps_total = bin.size()


## Charges one action's wear to the tool in `role`. True if it has just broken (or was broken).
func _wear(role: StringName) -> bool:
	if context.rules == null:
		return false
	var per: float = context.rules.tools.wear_per_action.get(role, 0.0)
	if per <= 0.0:
		return false
	return wear_tool(role, per)


func _on_tool_broken(role: StringName) -> void:
	if role == &"hammer":
		hammer.cancel()
	elif role == &"brush":
		stop_brush()
	var spare := false
	for c in context.tool_copies(role):
		if not c.broken and not c.get("equipped", false):
			spare = true
			break
	var name := "hammer" if role == &"hammer" else "brush"
	if spare:
		_say("The %s broke. Click a spare in the tool tray; the work is safe." % name)
	else:
		_say("The %s broke and there is no spare. Put the work down and come back with another." % name)


## Also false for the moment the hammer is swinging down: the blow lands first.
func _ready_for_action() -> bool:
	return accepting_input() and press_t < 0.0 and not hammer.swinging


func _clamp_to_tray(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, 0.0, tray.width), clampf(pos.y, 0.0, tray.height))


func _say(text: String) -> void:
	message = text
	message_left = 3.0


func _say_tired() -> void:
	_say("Out of stamina and mana: wait a moment for working stamina to return.")
	play_sound(&"press_refused")


# --- Unfinished work ----------------------------------------------------------------------------

func _save_state() -> Dictionary:
	var st := tray.snapshot()
	var bin_copy: Array = []
	for b in bin:
		bin_copy.append(b)
	if in_hand > 0.0:
		bin_copy.append(in_hand)
	st["bin"] = bin_copy
	st["lumps_total"] = lumps_total
	st["presses"] = presses
	st["swings"] = swings
	st["sweet_swings"] = sweet_swings
	st["strokes"] = strokes
	var last := last_press.duplicate()
	if last.has("deviations"):
		last["deviations"] = Array(last.deviations)
	st["last_press"] = last
	st["press_fresh"] = press_fresh
	st["press_stop_y"] = press_stop_y
	return st


func _restore_state(state: Dictionary) -> void:
	tray.restore(state)
	bin.clear()
	for b in state.get("bin", []):
		bin.append(float(b))
	in_hand = 0.0
	lumps_total = state.get("lumps_total", bin.size())
	presses = state.get("presses", 0)
	swings = state.get("swings", 0)
	sweet_swings = state.get("sweet_swings", 0)
	strokes = state.get("strokes", 0)
	last_press = (state.get("last_press", {}) as Dictionary).duplicate()
	if last_press.has("deviations"):
		last_press["deviations"] = PackedFloat32Array(last_press.deviations)
	press_stop_y = state.get("press_stop_y", 0.0)
	press_fresh = state.get("press_fresh", false)
	_press_revision = tray.revision if press_fresh else -1


# --- Input -------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if accepting_input() and CraftMinigame.is_space_press(event):
		compress()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _view == null:
		return
	if event is InputEventMouseMotion:
		_view.pointer = event.position
		_view.hover = _view.hit(event.position)
		var p := _view.to_tray(event.position)
		if brushing:
			move_brush(p)
		if hammer.charging:
			aim(p)
		_view.queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	_view.pointer = mb.position
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if hammer.charging:
				release_strike()
			stop_brush()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			stop_brush()
		accept_event()
		return
	if not accepting_input():
		return
	var where := _view.hit(mb.position)
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if where == &"die":
			start_brush(_view.to_tray(mb.position))
		accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	match where:
		&"bin":
			pick_ore()
		&"die":
			var p := _view.to_tray(mb.position)
			if in_hand > 0.0:
				drop_ore(p.x)
			elif mb.shift_pressed or active_tool == &"hammer":
				start_charge(p)
			else:
				start_brush(p)
		&"press":
			compress()
		&"take_out":
			take_out()
		&"put_down":
			put_down()
	accept_event()


# --- View --------------------------------------------------------------------------------------

func _build_view() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_view = PressingView.new()
	_view.game = self
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_tool_tray = CraftToolTray.new()
	add_child(_tool_tray)
	_tool_tray.bind(self, [&"hammer", &"brush"])
	_tool_tray.active_role = &"brush"
	_tool_tray.role_selected.connect(func(role: StringName) -> void: active_tool = role)
	resized.connect(_place_tool_tray)
	_place_tool_tray()


func _place_tool_tray() -> void:
	if _tool_tray == null or _view == null:
		return
	var p := _view.panel_rect()
	_tool_tray.position = Vector2(p.position.x + (p.size.x - _tool_tray.size.x) * 0.5, p.position.y + 8.0)
