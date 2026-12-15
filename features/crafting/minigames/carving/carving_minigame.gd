class_name CarvingMinigame
extends CraftMinigame
## Fireless carving (SMITHING_EXPANSION.md, spec section 8): an oversized Trufula blank sits in
## the bench clamp with the target shape drawn over it. Take the waste away with three tools
## until only the shape is left. No fire anywhere: Trufula burns.
##
##   Saw (1)     bulk removal along a straight line. Move it to the cut: it turns to face the way
##               you move it, hold Shift to move it without turning, Q / E or the wheel to turn
##               it finely. The dashed line shows where the cut will run (red where it would
##               cut into the shape). Hold the left button to grab the handle: the blade locks
##               to that line, and moving the mouse back and forth along it saws. A lump cut
##               free of the shape drops off the bench.
##   Chisel (2)  quick, local chips. Aim it the same way, then hold the left button (or Space) to
##               charge the hammer (the assembly swing) and let go in the green: a chip the length
##               of the blow comes off in front of the edge, in the chisel's direction. Hold too
##               long and the hammer shakes the chisel off its mark.
##   File (3)    fine finishing. Lay its face along the surface, hold the left button and move
##               back and forth along it: every exposed cell under the face loses a thin layer.
##               Move across while filing to take the face deeper.
##
## Everything taken away inside the outline is an overcut and never comes back. The step ends
## when the player presses Finish; it is graded on how close the piece is to the shape (waste
## left on, overcut) and on time. Cutting the shape in two is an F, and so is finishing with it
## badly gouged.
##
## Tools wear by the material they take out (never by time), times the workpiece's wear table
## (Boughsteel on Trufula 4x), and work at the tool's speed on it (0.5). A tool that breaks stops
## at once; the work stays as it is and a spare can be taken from the tool tray. The work can be
## put down at any time and picked up later (suspend), exactly as it was.
##
## Grade rules (MINIGAME_INTERFACE.md): a cruder saw cuts a wider kerf, cruder tools take less per
## stroke or blow, a worse hammer has a smaller sweet spot. None of it lowers the best score.

signal cut_made(info: Dictionary)

const CUES_DIR := "res://features/crafting/minigames/carving/cues/"
const SAW := &"carving_saw"
const CHISEL := &"carving_chisel"
const FILE := &"file"
const HAMMER := &"hammer"
const ROLES: Array[StringName] = [&"carving_saw", &"carving_chisel", &"file"]

var cfg: CarvingConfig
var block := CarvingBlock.new()
var shape_id: StringName = &"haft"

## The tool in hand.
var role: StringName = SAW
## Where the tool's working end is (cells) and which way it points (radians, handle -> tip).
var tip := Vector2(-6.0, 4.0)
var angle: float = 0.0
## Shift held: the tool moves without turning.
var rotation_locked: bool = false

## True while the saw's or the file's handle is held (the tool is locked to its line).
var engaged: bool = false
## Saw: where the cut started and how far it has run along `angle`.
var saw_origin := Vector2.ZERO
var kerf_length: float = 0.0
## File: where its face was put down, and how far it has been moved across since.
var file_origin := Vector2.ZERO
var file_offset: float = 0.0

var hammer := CraftHammerCharge.new()
## Seconds until the hammer can be raised again.
var recover: float = 0.0

## Stroke distance waiting to be worked (cells), capped per second by stroke_speed_max.
var pending_stroke: float = 0.0
## Running totals for the review and the tests.
var removed_by := {SAW: 0.0, CHISEL: 0.0, FILE: 0.0}
var wear_by := {SAW: 0.0, CHISEL: 0.0, FILE: 0.0}
var overcut_by := {SAW: 0.0, CHISEL: 0.0, FILE: 0.0}
var fell_cells: int = 0
var blows: int = 0
var breaks: int = 0
var message: String = ""

var tray: CraftToolTray
var _finish_button: Button
var _down_button: Button
var _rng := RandomNumberGenerator.new()
var _fx_rng := RandomNumberGenerator.new()
var _message_time: float = 0.0
var _settle_cooldown: float = 0.0
var _saw_stamina_run: float = 0.0
var _file_stamina_run: float = 0.0
var _saw_sound_run: float = 0.0
var _file_sound_run: float = 0.0
## Back-and-forth of the blade or file along its line (drawing only).
var _stroke_visual: float = 0.0
## Clock for the hand-tool sway (minigame seconds).
var _sway_time: float = 0.0
var _swing: float = 0.0
var _last_mouse := Vector2.INF
var _held_by_mouse: bool = false
var _particles: Array[Dictionary] = []
var _image: Image
var _texture: ImageTexture
var _drawn_revision: int = -1
var _measure_revision: int = -1
var _measure: Dictionary = {}
var _origin := Vector2.ZERO
var _cell_px: float = 6.0


# --- Contract ------------------------------------------------------------------------------------

func _start() -> void:
	cfg = context.config as CarvingConfig
	if cfg == null:
		cfg = load("res://data/config/crafting/carving.tres")
	CraftAudio.register_cues(CUES_DIR)
	_rng.seed = context.rng_seed
	_fx_rng.seed = context.rng_seed + 1
	shape_id = context.step.params.get("shape", cfg.default_shape) if context.step != null else cfg.default_shape
	if not cfg.shapes.has(shape_id):
		shape_id = cfg.default_shape
	block.sever_min_share = cfg.sever_min_share
	block.setup(cfg.blank_cells_long, cfg.blank_cells_high, cfg.shape(shape_id))
	var hammer_imp := context.implement(HAMMER)
	hammer.fill_seconds = hammer_imp.by_precision(cfg.charge_fill_seconds_best, cfg.charge_fill_seconds_worst)
	hammer.sweet_centre = cfg.sweet_centre
	hammer.sweet_half_width = hammer_imp.by_precision(cfg.sweet_half_width_best, cfg.sweet_half_width_worst) * context.tolerance()
	hammer.shake_cells_max = cfg.shake_max_cells
	hammer.shake_interval = cfg.shake_interval
	set_score_weights(cfg.speed_weight, cfg.precision_weight)
	tip = Vector2(block.w * 0.5, -4.0)
	angle = PI * 0.5
	tool_broken.connect(_on_tool_broken)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	select_tool(SAW)


func _supports_suspend() -> bool:
	return true


func _save_state() -> Dictionary:
	return {
		"shape": shape_id,
		"cells": block.cells_to_bytes(),
		"role": role, "tip": tip, "angle": angle,
		"removed_by": removed_by.duplicate(), "wear_by": wear_by.duplicate(),
		"overcut_by": overcut_by.duplicate(),
		"fell_cells": fell_cells, "blows": blows, "breaks": breaks,
	}


func _restore_state(state: Dictionary) -> void:
	if state.get("shape", shape_id) != shape_id:
		push_warning("CarvingMinigame: unfinished work was for shape %s, not %s" % [state.get("shape"), shape_id])
	if state.has("cells"):
		block.cells_from_bytes(state.cells)
	tip = state.get("tip", tip)
	angle = state.get("angle", angle)
	removed_by = state.get("removed_by", removed_by).duplicate()
	wear_by = state.get("wear_by", wear_by).duplicate()
	overcut_by = state.get("overcut_by", overcut_by).duplicate()
	fell_cells = state.get("fell_cells", 0)
	blows = state.get("blows", 0)
	breaks = state.get("breaks", 0)
	select_tool(state.get("role", SAW))
	_say("Picked up where you left off.")


func _tick(dt: float) -> void:
	_sway_time += dt
	hammer.tick(dt, _rng)
	recover = maxf(0.0, recover - dt)
	_swing = maxf(0.0, _swing - dt * 5.0)
	var allowed := cfg.stroke_speed_max * dt
	var s := minf(pending_stroke, allowed)
	pending_stroke = 0.0
	if engaged and s > 0.0:
		if role == SAW:
			_saw_work(s)
		elif role == FILE:
			_file_work(s)
	_settle_cooldown -= dt
	if block.needs_settle and _settle_cooldown <= 0.0:
		_settle()
	_tick_particles(dt)
	if _message_time > 0.0:
		_message_time -= dt
		if _message_time <= 0.0:
			message = ""
	queue_redraw()


func _guide_lines() -> Array[String]:
	var lines: Array[String] = [
		"Carve the blank down to the dashed outline. Nothing is fired: Trufula burns.",
		"1 Saw: move it to the cut (it turns the way you move; hold Shift to move it without turning; Q / E or the wheel to turn it). Hold the left button to grab the handle, then move back and forth along the dashed line. Lumps cut free fall off.",
		"2 Chisel: aim it, hold the left button or Space to charge the hammer, let go in the green. The chip comes off in front of the edge, the way the chisel points. Overcharged blows shake it off its mark.",
		"3 File: lay the face along the surface, hold the left button and move back and forth along it. Move across while filing to go deeper. Takes a thin layer off whatever is exposed.",
		"Red shows where a tool would cut into the shape. Anything cut inside the outline stays cut.",
		"Tools wear by the wood they take out. A broken tool stops; click a spare in the tool tray. Put it down keeps the work exactly as it is.",
	]
	var speed := context.tool_speed(SAW)
	var wear := context.tool_wear_factor(SAW)
	if not is_equal_approx(speed, 1.0) or not is_equal_approx(wear, 1.0):
		lines.append("These tools cut %s at %d%% speed and wear %sx as fast." % [context.material.display_name if context.material else "it", roundi(speed * 100.0), _num(wear)])
	return lines


# --- Tools: choosing and placing ----------------------------------------------------------------------

func select_tool(r: StringName) -> void:
	if not ROLES.has(r):
		return
	if engaged:
		_disengage()
	if hammer.charging:
		hammer.cancel()
	role = r
	if tray != null:
		tray.active_role = r
	play_sound(&"carve_select")
	if not tool_ready(r):
		_say_broken(r)


## True if the tool in `r` can be used (it is there and not broken).
func tool_ready(r: StringName) -> bool:
	return context.has_implement(r) and not context.tool_broken(r)


## True if any working copy of `r` is left (in hand or as a spare).
func tool_available(r: StringName) -> bool:
	for c in context.tool_copies(r):
		if not c.broken:
			return true
	return tool_ready(r) and context.tool_copies(r).is_empty()


## Takes the first working spare of `r` in hand (the tray does the same on a click).
func take_spare(r: StringName) -> bool:
	for c in context.tool_copies(r):
		if not c.broken and not c.get("equipped", false):
			return swap_tool(r, c.item_id, c.grade, c.index)
	return false


## Visible wobble of the tool in hand while it is being placed (cells). A cruder tool (lower
## precision) wobbles further; the best tools hold still. It traces a slow figure eight that is
## drawn on screen, so the player can time or steer against it (MINIGAME_INTERFACE rule 2).
## Once the tool bites (saw or file grabbed, chisel struck) it is fixed where it landed.
func sway_now(r: StringName = &"") -> Vector2:
	return sway_at(_sway_time, r)


func sway_at(t: float, r: StringName = &"") -> Vector2:
	var use := r if r != &"" else role
	if context == null or not context.has_implement(use):
		return Vector2.ZERO
	var amp := cfg.tool_sway_cells_worst * context.sway(use)
	if amp <= 0.0:
		return Vector2.ZERO
	var w := TAU / maxf(0.1, cfg.tool_sway_cycle_seconds)
	return Vector2(sin(w * t), sin(2.0 * w * t) * 0.5) * amp


## Where the tool would land right now: the hand's point plus the sway (the tip once engaged).
func work_point() -> Vector2:
	return tip if engaged else tip + sway_now()


func direction() -> Vector2:
	return Vector2.from_angle(angle)


## Puts the tool's working end at `p`, pointing at `a` (scripted players; a human uses move_tip).
func set_pose(p: Vector2, a: float) -> void:
	if engaged:
		return
	tip = p
	angle = a


## Moves the tool's working end to `p`. Unless rotation is locked (Shift), the handle trails
## behind, so the tool turns to face the way it is moved.
func move_tip(p: Vector2) -> void:
	if engaged:
		return
	if not rotation_locked:
		var handle := tip - direction() * cfg.handle_trail_cells
		var lead := p - handle
		if lead.length() > 0.001:
			angle = lead.angle()
	tip = p


func rotate_by(radians: float) -> void:
	if engaged:
		return
	angle = wrapf(angle + radians, -PI, PI)


func set_rotation_locked(locked: bool) -> void:
	rotation_locked = locked


# --- Saw ---------------------------------------------------------------------------------------------

func saw_half_width() -> float:
	return context.implement(SAW).by_precision(cfg.saw_kerf_half_width_best, cfg.saw_kerf_half_width_worst)


## Cells the kerf runs per cell of stroke, on this workpiece.
func saw_bite() -> float:
	return context.implement(SAW).by_power(cfg.saw_bite_best, cfg.saw_bite_worst) * context.tool_speed(SAW)


## Where the saw's cutting front is.
func saw_front() -> Vector2:
	return saw_origin + direction() * kerf_length


## Grabs the saw's handle: the blade locks to the line it points along.
func saw_grab() -> bool:
	if not accepting_input() or role != SAW or engaged:
		return false
	if not tool_ready(SAW):
		_say_broken(SAW)
		return false
	tip = work_point()
	engaged = true
	saw_origin = tip
	kerf_length = 0.0
	return true


## Pushes or pulls the blade `distance` cells along its line (either sign counts).
func saw_stroke(distance: float) -> void:
	if engaged and role == SAW:
		pending_stroke += absf(distance)
		_stroke_visual += distance


func saw_release() -> void:
	if engaged and role == SAW:
		_disengage()


func _saw_work(s: float) -> void:
	var dir := direction()
	var front := saw_front()
	var hw := saw_half_width()
	# In open air the blade just slides along its line; in wood it bites.
	var in_wood := _material_near(front + dir * 0.5, hw)
	var advance := s * (saw_bite() if in_wood else 1.0)
	var new_front := front + dir * advance
	var r := block.kerf(front, new_front, hw)
	kerf_length += advance
	tip = saw_origin + dir * kerf_length
	_saw_stamina_run += s
	while _saw_stamina_run >= cfg.saw_stroke_cells:
		_saw_stamina_run -= cfg.saw_stroke_cells
		if not spend_stamina_for(&"saw_stroke"):
			_say("Out of breath: wait a moment.")
			_disengage()
			return
	_saw_sound_run += s
	if in_wood and _saw_sound_run >= cfg.saw_stroke_cells * 0.5:
		_saw_sound_run = 0.0
		play_sound(&"carve_saw")
	_after_removal(SAW, r, cfg.saw_wear_per_cell)


# --- Chisel and hammer ---------------------------------------------------------------------------

## Length of a full chip on this workpiece.
func chip_length() -> float:
	return context.implement(CHISEL).by_power(cfg.chip_length_best, cfg.chip_length_worst) * context.tool_speed(CHISEL)


## Starts raising the hammer over the chisel. False if it cannot be raised now.
func hold_hammer() -> bool:
	if not accepting_input() or role != CHISEL or hammer.charging or recover > 0.0:
		return false
	if not tool_ready(CHISEL):
		_say_broken(CHISEL)
		return false
	hammer.hold()
	return true


## Lets go of the hammer: the blow drives the chisel. Returns the blow's info ({} if none).
func release_hammer() -> Dictionary:
	if not hammer.charging:
		return {}
	if not accepting_input():
		hammer.cancel()
		return {}
	return strike(hammer.release())


## One blow from a CraftHammerCharge release ({charge, in_sweet, power, shake}).
func strike(b: Dictionary) -> Dictionary:
	if b.is_empty() or role != CHISEL or not tool_ready(CHISEL):
		return {}
	if not spend_stamina_for(&"chisel_strike"):
		_say("Out of breath: wait a moment.")
		return {}
	blows += 1
	recover = cfg.chisel_recover_seconds
	_swing = 1.0
	var shake: Vector2 = b.get("shake", Vector2.ZERO)
	var edge := work_point() + shake
	var length := chip_length() * float(b.power)
	var r := block.chip(edge, direction(), length, cfg.chip_half_width)
	play_impact(&"carve_chisel")
	wear_action(HAMMER)
	if shake.length() > 0.3:
		_say("The hammer shook: the chisel jumped off its mark.")
	elif r.removed <= 0.0:
		_say("The chisel bit only air.")
	var info := {"removed": r.removed, "overcut": r.overcut, "length": length, "shake": shake, "in_sweet": b.get("in_sweet", false)}
	_after_removal(CHISEL, r, cfg.chisel_wear_per_cell)
	cut_made.emit(info)
	return info


# --- File --------------------------------------------------------------------------------------------

func file_bite() -> float:
	return context.implement(FILE).by_power(cfg.file_bite_best, cfg.file_bite_worst) * context.tool_speed(FILE)


## Centre of the file's face right now.
func file_centre() -> Vector2:
	if engaged and role == FILE:
		return file_origin + direction().orthogonal() * file_offset
	return work_point()


## Presses the file onto the work where it lies.
func file_grab() -> bool:
	if not accepting_input() or role != FILE or engaged:
		return false
	if not tool_ready(FILE):
		_say_broken(FILE)
		return false
	tip = work_point()
	engaged = true
	file_origin = tip
	file_offset = 0.0
	return true


## Moves the file `distance` cells along its face (either sign counts).
func file_stroke(distance: float) -> void:
	if engaged and role == FILE:
		pending_stroke += absf(distance)
		_stroke_visual += distance


## Moves the pressed file across its face (positive is to the face's left), to work deeper.
func file_shift(distance: float) -> void:
	if engaged and role == FILE:
		file_offset += distance
		tip = file_centre()


func file_release() -> void:
	if engaged and role == FILE:
		_disengage()


## Material still under the file's face: {waste, target}.
func file_face_material() -> Dictionary:
	return block.face_material(file_centre(), direction(), cfg.file_length_cells, cfg.file_thickness_cells)


func _file_work(s: float) -> void:
	var r := block.abrade(file_centre(), direction(), cfg.file_length_cells, cfg.file_thickness_cells, s * file_bite())
	_file_stamina_run += s
	while _file_stamina_run >= cfg.file_stroke_cells:
		_file_stamina_run -= cfg.file_stroke_cells
		if not spend_stamina_for(&"file_stroke"):
			_say("Out of breath: wait a moment.")
			_disengage()
			return
	_file_sound_run += s
	if r.removed > 0.0 and _file_sound_run >= cfg.file_stroke_cells * 0.5:
		_file_sound_run = 0.0
		play_sound(&"carve_file")
	_after_removal(FILE, r, cfg.file_wear_per_cell)


# --- Shared ----------------------------------------------------------------------------------------

## Charges wear for what a tool took out (never for time), records it and throws shavings.
func _after_removal(r_role: StringName, r: Dictionary, wear_per_cell: float) -> void:
	if r.removed <= 0.0:
		return
	removed_by[r_role] += r.removed
	overcut_by[r_role] += r.overcut
	var units: float = r.removed * wear_per_cell
	wear_by[r_role] += units * context.tool_wear_factor(r_role)
	_spawn_shavings(r.points, r_role)
	wear_tool(r_role, units)


func _on_tool_broken(r: StringName) -> void:
	breaks += 1
	if r == role:
		_disengage()
		if hammer.charging:
			hammer.cancel()
	if not ROLES.has(r):
		return
	_say_broken(r)
	# Every carving tool gone: the work is kept until spares are found.
	var any := false
	for x in ROLES:
		if tool_available(x):
			any = true
	if not any and running:
		put_down("Waiting for tools")


func _say_broken(r: StringName) -> void:
	var name := String(r).replace("carving_", "").replace("_", " ")
	if tool_available(r):
		_say("The %s broke. Click a spare in the tool tray: the work is kept." % name)
	else:
		_say("Every %s is broken. Use another tool, or put the work down." % name)


func _disengage() -> void:
	engaged = false
	pending_stroke = 0.0
	kerf_length = 0.0
	file_offset = 0.0


func _material_near(p: Vector2, r: float) -> bool:
	for j in range(floori(p.y - r), floori(p.y + r) + 1):
		for i in range(floori(p.x - r), floori(p.x + r) + 1):
			if block.present(i, j) and Vector2(i + 0.5, j + 0.5).distance_to(p) <= r + 0.5:
				return true
	return false


func _settle() -> void:
	_settle_cooldown = 0.1
	block.settle()
	for f in block.fallen:
		fell_cells += int(f.cells)
		_spawn_chunk(f)
		play_sound(&"carve_chunk")
	block.fallen.clear()
	if block.severed and running:
		fail(&"severed", "The haft was cut clean through.")


## Precision of the piece as it stands (0 to 1).
func precision_now() -> float:
	return precision_for(measure())


func measure() -> Dictionary:
	if _measure_revision != block.revision:
		_measure = block.measure()
		_measure_revision = block.revision
	return _measure


func precision_for(m: Dictionary) -> float:
	var e := clampf((m.excess_depth - cfg.excess_tolerance_depth) / maxf(0.001, cfg.excess_depth_for_zero - cfg.excess_tolerance_depth), 0.0, 1.0)
	var o := clampf((m.overcut_depth - cfg.overcut_tolerance_depth) / maxf(0.001, cfg.overcut_depth_for_zero - cfg.overcut_tolerance_depth), 0.0, 1.0)
	return clampf(1.0 - e - o, 0.0, 1.0)


## Ends the step and has the piece judged against its shape.
func finish() -> void:
	if not running:
		return
	_disengage()
	if block.needs_settle:
		_settle()
		if not running:
			return
	var m := measure()
	add_note("Waste left on: %s cells deep on average (%d%% of the waste removed)." % [_num(m.excess_depth), roundi(m.waste_removed_share * 100.0)])
	add_note("Cut into the shape: %s cells deep on average." % _num(m.overcut_depth))
	add_note("Saw took out %d, chisel %d, file %d; %d fell away." % [roundi(removed_by[SAW]), roundi(removed_by[CHISEL]), roundi(removed_by[FILE]), fell_cells])
	if m.overcut_depth > cfg.overcut_fail_depth:
		fail(&"overcut", "The haft was cut away too deep to use.")
		return
	complete(precision_for(m))


## Puts the work down to finish later. Nothing done is lost.
func put_down(stage: String = "") -> void:
	if not running:
		return
	_disengage()
	if block.needs_settle:
		block.settle()
		block.fallen.clear()
	var m := measure()
	if stage == "":
		stage = "Carved %d%%" % roundi(m.waste_removed_share * 100.0)
	suspend(stage, m.waste_removed_share, precision_for(m))


func _say(text: String) -> void:
	message = text
	_message_time = 3.0


static func _num(v: float) -> String:
	return ("%.2f" % v).trim_suffix("0").trim_suffix("0").trim_suffix(".")


# --- Input --------------------------------------------------------------------------------------------

func to_cells(screen: Vector2) -> Vector2:
	return (screen - _origin) / maxf(1.0, _cell_px)


func to_screen(c: Vector2) -> Vector2:
	return _origin + c * _cell_px


func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if event is InputEventMouseMotion:
		var p := to_cells(event.position)
		set_rotation_locked(event.shift_pressed)
		if engaged:
			var d := p - (_last_mouse if _last_mouse != Vector2.INF else p)
			var along := d.dot(direction())
			if role == SAW:
				saw_stroke(along)
			elif role == FILE:
				file_stroke(along)
				file_shift(d.dot(direction().orthogonal()))
		else:
			move_tip(p)
		_last_mouse = p
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		rotate_by(deg_to_rad(cfg.rotate_step_degrees) * (-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_last_mouse = to_cells(event.position)
		if event.pressed:
			match role:
				SAW: saw_grab()
				FILE: file_grab()
				CHISEL:
					if hold_hammer():
						_held_by_mouse = true
		else:
			match role:
				SAW: saw_release()
				FILE: file_release()
				CHISEL:
					if _held_by_mouse:
						_held_by_mouse = false
						release_hammer()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or event.echo or not accepting_input():
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_SHIFT:
		set_rotation_locked(event.pressed)
		return
	if key == KEY_SPACE:
		if event.pressed:
			if role == CHISEL and hold_hammer():
				_held_by_mouse = false
		elif hammer.charging and not _held_by_mouse:
			release_hammer()
		get_viewport().set_input_as_handled()
		return
	if not event.pressed:
		return
	match key:
		KEY_1: select_tool(SAW)
		KEY_2: select_tool(CHISEL)
		KEY_3: select_tool(FILE)
		KEY_Q: rotate_by(-deg_to_rad(cfg.rotate_step_degrees))
		KEY_E: rotate_by(deg_to_rad(cfg.rotate_step_degrees))
		_: return
	get_viewport().set_input_as_handled()


# --- UI and drawing (placeholder art, drawn in code) --------------------------------------------------

const WALL := Color(0.13, 0.115, 0.12)
const BENCH := Color(0.36, 0.26, 0.17)
const BENCH_DARK := Color(0.26, 0.18, 0.11)
const STEEL := Color(0.6, 0.62, 0.68)
const STEEL_DARK := Color(0.33, 0.35, 0.4)
const ADAMANTITE := Color(0.62, 0.48, 0.95)
## Trufula: a pale heartwood under a darker, rough outer layer.
const HEART := Color(0.86, 0.72, 0.5)
const HEART_DARK := Color(0.74, 0.58, 0.38)
const RIND := Color(0.5, 0.36, 0.3)
const RIND_DARK := Color(0.4, 0.27, 0.23)
const GOUGE := Color(0.85, 0.22, 0.18)
const OUTLINE := Color(1.0, 0.85, 0.35)
const WARN_RED := Color(1.0, 0.3, 0.25)
const SWEET := Color(0.35, 0.78, 0.4)


func _build_ui() -> void:
	tray = CraftToolTray.new()
	add_child(tray)
	tray.bind(self, ROLES)
	tray.role_selected.connect(select_tool)
	var box := CraftUi.vbox(6)
	box.name = "Buttons"
	add_child(box)
	_finish_button = CraftUi.button("Finish carving", finish, Vector2(CraftToolTray.WIDTH, 36), "Have the piece judged against the outline.")
	_down_button = CraftUi.button("Put it down for later", func() -> void: put_down(), Vector2(CraftToolTray.WIDTH, 32), "Keep the work exactly as it is and carry on later.")
	box.add_child(_finish_button)
	box.add_child(_down_button)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if tray == null:
		return
	tray.position = Vector2(size.x - tray.size.x - 16.0, 16.0)
	var box := get_node_or_null("Buttons") as Control
	if box != null:
		box.position = Vector2(size.x - CraftToolTray.WIDTH - 16.0, tray.position.y + tray.size.y + 10.0)
	var left := 40.0
	var right := size.x - CraftToolTray.WIDTH - 56.0
	var top := 96.0
	var bottom := size.y - 150.0
	var avail := Vector2(maxf(100.0, right - left), maxf(60.0, bottom - top))
	_cell_px = clampf(floorf(minf(avail.x / block.w, avail.y / block.h)), 2.0, 14.0)
	var grid := Vector2(block.w, block.h) * _cell_px
	_origin = Vector2(left + (avail.x - grid.x) * 0.5, top + (avail.y - grid.y) * 0.5).floor()


func _draw() -> void:
	if cfg == null:
		return
	if _cell_px <= 0.0 or (size.x > 0.0 and _origin == Vector2.ZERO):
		_layout()
	var font := MinigameArt.font()
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), WALL)
	var grid := Vector2(block.w, block.h) * _cell_px
	# Bench top and the clamp (passive: two jaws holding the blank by its ends).
	var bench := Rect2(_origin.x - 70.0, _origin.y + grid.y + 26.0, grid.x + 140.0, 34.0)
	draw_rect(bench, BENCH)
	draw_rect(Rect2(bench.position + Vector2(0, bench.size.y - 6.0), Vector2(bench.size.x, 6.0)), BENCH_DARK)
	_draw_clamp(grid, bench)
	_draw_block(grid)
	_draw_outline()
	_draw_preview()
	_draw_particles()
	_draw_tool()
	# Text.
	draw_string(font, Vector2(24, 34), "Carving: %s  (no fire)" % cfg.shape_name(shape_id), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, CraftUi.TEXT)
	draw_string(font, Vector2(24, 60), _hint(), HORIZONTAL_ALIGNMENT_LEFT, size.x - CraftToolTray.WIDTH - 60.0, 15, CraftUi.MUTED)
	var m := measure()
	var y := size.y - 92.0
	var stats := "Waste removed %d%%    Overcut %s cells deep    Precision if finished now %d%%    Time %ds / par %ds" % [
		roundi(m.waste_removed_share * 100.0), _num(m.overcut_depth), roundi(precision_for(m) * 100.0),
		roundi(elapsed()), roundi(context.par_seconds)]
	draw_string(font, Vector2(24, y), stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CraftUi.TEXT)
	var speed := context.tool_speed(role)
	var wear := context.tool_wear_factor(role)
	var tool_line := "%s: %d%% speed, %sx wear on %s." % [context.implement(role).describe(), roundi(speed * 100.0), _num(wear),
		context.material.display_name if context.material else "this"]
	draw_string(font, Vector2(24, y + 24.0), tool_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CraftUi.WARN if speed < 1.0 else CraftUi.MUTED)
	if message != "":
		draw_string(font, Vector2(24, y + 50.0), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CraftUi.WARN)
	if not tool_ready(role):
		var r := Rect2(_origin + Vector2(grid.x * 0.5 - 220.0, -44.0), Vector2(440, 30))
		draw_rect(r, Color(0.25, 0.06, 0.05, 0.9))
		draw_string(font, r.position + Vector2(10, 21), "Tool broken: pick a spare in the tray", HORIZONTAL_ALIGNMENT_CENTER, 420, 16, Color(1, 0.8, 0.75))


func _hint() -> String:
	match role:
		SAW:
			if engaged:
				return "Move the mouse back and forth along the line to saw. Let go to stop."
			return "1 Saw: move to the cut (Shift: move without turning; Q / E or wheel: turn). Hold the left button and stroke along the line."
		CHISEL:
			return "2 Chisel: aim it at the waste. Hold the left button (or Space), let go in the green: a chip comes off where it points."
		FILE:
			if engaged:
				return "Stroke back and forth along the file. Move across it to work deeper. Let go to lift it."
			return "3 File: lay it along the surface (Shift: move without turning). Hold the left button and stroke along it."
	return ""


func _draw_clamp(grid: Vector2, bench: Rect2) -> void:
	# The jaws close on whatever is left of the ends, along the centre line.
	var row := int(block.centre_y())
	var left := 0
	while left < block.w - 1 and not block.present(left, row):
		left += 1
	var right := block.w - 1
	while right > 0 and not block.present(right, row):
		right -= 1
	for side in [-1.0, 1.0]:
		var x: float = to_screen(Vector2(left, 0)).x - 16.0 if side < 0.0 else to_screen(Vector2(right + 1, 0)).x
		var jaw := Rect2(x, _origin.y + grid.y * 0.3, 16.0, grid.y * 0.4)
		draw_rect(jaw, STEEL)
		draw_rect(jaw, STEEL_DARK, false, 2.0)
		var post := Rect2(x + 3.0, jaw.end.y, 10.0, bench.position.y - jaw.end.y)
		draw_rect(post, STEEL_DARK)
		# The screw that pushes the jaw in, running out to the end of the bench.
		var outer: float = bench.position.x + 8.0 if side < 0.0 else bench.end.x - 8.0
		var sx0: float = minf(outer, x + 8.0)
		var sx1: float = maxf(outer, x + 8.0)
		draw_rect(Rect2(sx0, _origin.y + grid.y * 0.5 - 3.0, sx1 - sx0, 6.0), STEEL_DARK)
		draw_circle(Vector2(outer, _origin.y + grid.y * 0.5), 7.0, STEEL)


func _cell_colour(i: int, j: int, v: float, is_t: bool) -> Color:
	var grain := 0.5 + 0.5 * sin(float(j) * 1.7 + sin(float(i) * 0.23 + float(j) * 0.4) * 2.0)
	if is_t:
		var base := HEART.lerp(HEART_DARK, grain * 0.45)
		if v >= 0.999:
			return base
		# Wood gone from inside the outline: a red gouge that never heals.
		var g := GOUGE.lerp(base, v * 0.6)
		g.a = 0.55 + 0.45 * v
		return g
	var c := RIND.lerp(RIND_DARK, grain * 0.5)
	# Filed-down cells show the paler wood beneath.
	c = c.lerp(HEART_DARK, (1.0 - v) * 0.6)
	c.a = clampf(v * 1.4, 0.0, 1.0) if v > 0.0 else 0.0
	return c


func _draw_block(grid: Vector2) -> void:
	if _image == null or _image.get_width() != block.w:
		_image = Image.create(block.w, block.h, false, Image.FORMAT_RGBA8)
		_texture = ImageTexture.create_from_image(_image)
		_drawn_revision = -1
	if _drawn_revision != block.revision:
		for j in block.h:
			for i in block.w:
				var v := block.cells[j * block.w + i]
				var t := block.target[j * block.w + i] == 1
				if v <= 0.0 and not t:
					_image.set_pixel(i, j, Color(0, 0, 0, 0))
				else:
					_image.set_pixel(i, j, _cell_colour(i, j, v, t))
		_texture.update(_image)
		_drawn_revision = block.revision
	draw_texture_rect(_texture, Rect2(_origin, grid), false)


func _draw_outline() -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var cy := block.centre_y()
	for p in block.profile:
		top.append(to_screen(Vector2(p.x, cy - p.y)))
		bottom.append(to_screen(Vector2(p.x, cy + p.y)))
	for line in [top, bottom]:
		for k in line.size() - 1:
			draw_dashed_line(line[k], line[k + 1], OUTLINE, 1.5, 6.0)
	draw_dashed_line(top[0], bottom[0], OUTLINE, 1.5, 6.0)
	draw_dashed_line(top[top.size() - 1], bottom[bottom.size() - 1], OUTLINE, 1.5, 6.0)


## Shows where the tool in hand would cut before it cuts: the line, chip or face, with the cells
## it would take from the shape in red.
func _draw_preview() -> void:
	if not tool_ready(role):
		return
	var dir := direction()
	var hits := PackedVector2Array()
	match role:
		SAW:
			var from := saw_front() if engaged else work_point()
			var to := from + dir * _distance_to_exit(from, dir)
			var hw := saw_half_width()
			draw_dashed_line(to_screen(from), to_screen(to), Color(1, 1, 1, 0.75), 1.5, 8.0)
			var n := dir.orthogonal() * hw
			draw_line(to_screen(from + n), to_screen(to + n), Color(1, 1, 1, 0.18), 1.0)
			draw_line(to_screen(from - n), to_screen(to - n), Color(1, 1, 1, 0.18), 1.0)
			hits = block.kerf_target_cells(from, to, hw)
		CHISEL:
			var length := chip_length() * (hammer.power_share(hammer.charge) if hammer.charging else 1.0)
			var pts := PackedVector2Array()
			for k in 25:
				var u := float(k) / 24.0
				var along := u * length
				var across := cfg.chip_half_width * sin(u * PI)
				pts.append(to_screen(work_point() + dir * along + dir.orthogonal() * across))
			for k in range(24, -1, -1):
				var u := float(k) / 24.0
				pts.append(to_screen(work_point() + dir * u * length - dir.orthogonal() * cfg.chip_half_width * sin(u * PI)))
			draw_polyline(pts, Color(1, 1, 1, 0.6), 1.5)
			hits = block.chip_target_cells(work_point(), dir, length, cfg.chip_half_width)
		FILE:
			var c := file_centre()
			var a := c - dir * cfg.file_length_cells * 0.5
			var n := dir.orthogonal() * cfg.file_thickness_cells * 0.5
			var poly := PackedVector2Array([to_screen(a + n), to_screen(a + dir * cfg.file_length_cells + n),
				to_screen(a + dir * cfg.file_length_cells - n), to_screen(a - n), to_screen(a + n)])
			draw_polyline(poly, Color(1, 1, 1, 0.5), 1.0)
			for cell in block.face_cells(c, dir, cfg.file_length_cells, cfg.file_thickness_cells):
				if block.is_target(cell.x, cell.y) and block.exposed(cell.x, cell.y):
					hits.append(Vector2(cell.x + 0.5, cell.y + 0.5))
	for p in hits:
		draw_rect(Rect2(to_screen(p - Vector2(0.5, 0.5)), Vector2.ONE * _cell_px), Color(WARN_RED, 0.75))


## Distance along `dir` from `p` until the line leaves the blank (or 0 if it never enters).
func _distance_to_exit(p: Vector2, dir: Vector2) -> float:
	var best := 0.0
	var t := 0.0
	var inside_seen := false
	while t < block.w + block.h + 40.0:
		var q := p + dir * t
		var inside := q.x >= 0.0 and q.y >= 0.0 and q.x <= block.w and q.y <= block.h
		if inside:
			inside_seen = true
			best = t
		elif inside_seen:
			break
		t += 1.0
	return best + 1.0


func _tool_colour(r: StringName) -> Color:
	var imp := context.implement(r)
	return ADAMANTITE if imp.material != null and imp.material.id == &"adamantite" else STEEL


func _draw_tool() -> void:
	var dir := direction()
	var n := dir.orthogonal()
	var px := _cell_px
	var broken := not tool_ready(role)
	match role:
		SAW:
			# Blade from the cutting front back toward the handle, sliding with each stroke.
			var slide := sin(_stroke_visual * 0.35) * 3.0 if engaged else 0.0
			var front := work_point() + dir * slide
			var back := front - dir * cfg.saw_blade_cells
			var w := 1.4
			var blade := PackedVector2Array([to_screen(front + n * w * 0.5), to_screen(front - n * w * 0.5),
				to_screen(back - n * w * 0.5), to_screen(back + n * w * 0.5)])
			draw_colored_polygon(blade, _tool_colour(SAW).darkened(0.4 if broken else 0.0))
			# Teeth along the cutting edge.
			var k := 0.0
			while k < cfg.saw_blade_cells:
				var b := back + dir * k - n * w * 0.5
				draw_line(to_screen(b), to_screen(b + dir * 0.5 - n * 0.6), STEEL_DARK, 1.0)
				k += 1.0
			_draw_handle(back, -dir, engaged)
		CHISEL:
			var raise := 0.0
			var shake := hammer.shake_offset()
			var edge := work_point() + shake
			var shank_end := edge - dir * 9.0
			draw_line(to_screen(edge), to_screen(shank_end), _tool_colour(CHISEL).darkened(0.4 if broken else 0.0), maxf(3.0, px * 1.3))
			draw_line(to_screen(edge - n * 0.7), to_screen(edge + n * 0.7), Color(0.95, 0.95, 1.0), 2.0)
			_draw_handle(shank_end, -dir, false)
			# The hammer, raised by the charge and coming down after a blow.
			if hammer.charging:
				raise = 1.0 + hammer.charge * 4.0
			elif _swing > 0.0:
				raise = _swing * 3.0
			var butt := shank_end - dir * 6.0
			var head_c := butt - dir * (1.8 + raise)
			var head := PackedVector2Array([to_screen(head_c + n * 2.6 - dir * 1.1), to_screen(head_c + n * 2.6 + dir * 1.1),
				to_screen(head_c - n * 2.6 + dir * 1.1), to_screen(head_c - n * 2.6 - dir * 1.1)])
			draw_colored_polygon(head, STEEL_DARK)
			draw_line(to_screen(head_c), to_screen(head_c + n * 9.0 - dir * 1.0), HEART_DARK, maxf(2.0, px * 0.7))
			_draw_charge_bar(to_screen(tip) + Vector2(24, -70))
		FILE:
			var c := file_centre() + dir * (sin(_stroke_visual * 0.3) * 2.5 if engaged else 0.0)
			var a := c - dir * cfg.file_length_cells * 0.5
			var b := c + dir * cfg.file_length_cells * 0.5
			var t := cfg.file_thickness_cells * 0.35
			var face := PackedVector2Array([to_screen(a + n * t), to_screen(b + n * t), to_screen(b - n * t), to_screen(a - n * t)])
			draw_colored_polygon(face, _tool_colour(FILE).darkened(0.45 if broken else 0.1))
			var k := 0.0
			while k < cfg.file_length_cells:
				var p := a + dir * k
				draw_line(to_screen(p - n * t), to_screen(p + dir * 0.7 + n * t), STEEL_DARK, 1.0)
				k += 0.8
			_draw_handle(a, -dir, engaged)


func _draw_handle(at: Vector2, out: Vector2, held: bool) -> void:
	var n := out.orthogonal()
	var end := at + out * 6.0
	var poly := PackedVector2Array([to_screen(at + n * 0.9), to_screen(end + n * 1.2), to_screen(end - n * 1.2), to_screen(at - n * 0.9)])
	draw_colored_polygon(poly, Color(0.45, 0.3, 0.18) if not held else Color(0.62, 0.44, 0.26))
	if held:
		draw_circle(to_screen(at + out * 3.0), maxf(4.0, _cell_px * 1.2), Color(1, 0.85, 0.6, 0.35))


func _draw_charge_bar(at: Vector2) -> void:
	var r := Rect2(at, Vector2(14, 64))
	draw_rect(r, Color(0.05, 0.05, 0.06, 0.9))
	var lo := hammer.sweet_low()
	var hi := hammer.sweet_high()
	draw_rect(Rect2(r.position.x, r.end.y - r.size.y * hi, r.size.x, r.size.y * (hi - lo)), Color(SWEET, 0.7))
	var c := hammer.charge
	draw_rect(Rect2(r.position.x + 3, r.end.y - r.size.y * c, r.size.x - 6, r.size.y * c), CraftUi.WARN if hammer.overcharge() > 0.0 else CraftUi.TEXT)
	draw_rect(r, Color(1, 1, 1, 0.3), false, 1.0)


# --- Shavings and falling lumps (visual only) --------------------------------------------------------

func _spawn_shavings(points: PackedVector2Array, r: StringName) -> void:
	var step := maxi(1, points.size() / 10)
	for k in range(0, points.size(), step):
		var p := points[k]
		var t := block.is_target(floori(p.x), floori(p.y))
		var vel := Vector2(_fx_rng.randf_range(-6.0, 6.0), _fx_rng.randf_range(-10.0, -2.0))
		if r == FILE:
			vel *= 0.4
		_particles.append({"pos": p, "vel": vel, "life": _fx_rng.randf_range(0.6, 1.2),
			"size": 0.5 if r == FILE else _fx_rng.randf_range(0.6, 1.2),
			"col": HEART if t else RIND.lerp(HEART_DARK, _fx_rng.randf() * 0.5), "curl": r == SAW})
	if _particles.size() > 400:
		_particles = _particles.slice(_particles.size() - 400)


func _spawn_chunk(f: Dictionary) -> void:
	var members: PackedInt32Array = f.get("members", PackedInt32Array())
	var step := maxi(1, members.size() / 40)
	var kick := Vector2(_fx_rng.randf_range(-4.0, 4.0), 2.0)
	for k in range(0, members.size(), step):
		var m := members[k]
		_particles.append({"pos": Vector2(m % block.w + 0.5, m / block.w + 0.5), "vel": kick + Vector2(_fx_rng.randf_range(-1, 1), 0),
			"life": 1.4, "size": 1.6, "col": RIND, "curl": false})


func _tick_particles(dt: float) -> void:
	for p in _particles:
		p.vel += Vector2(0, 40.0) * dt
		p.pos += p.vel * dt
		p.life -= dt
	_particles = _particles.filter(func(p: Dictionary) -> bool: return p.life > 0.0)


func _draw_particles() -> void:
	for p in _particles:
		var c: Color = p.col
		c.a = clampf(p.life, 0.0, 1.0)
		var s: float = p.size * _cell_px
		if p.curl:
			draw_arc(to_screen(p.pos), s * 0.6, 0.0, PI * 1.4, 6, c, 1.5)
		else:
			draw_rect(Rect2(to_screen(p.pos) - Vector2(s, s) * 0.5, Vector2(s, s)), c)
