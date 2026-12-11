class_name ForgingMinigame
extends CraftMinigame
## Forging (BLACKSMITHING_DESIGN.md section 9.3): hammer and chisel a hot billet into the target
## shape drawn on the anvil, then press Done.
##
## Controls (mouse and Space): hover the anvil to aim, left-click to strike as the ring closes.
## Hit the side of a lump to push its excess metal that way; hit its centre to spread it. Click a
## tool on the rack (or keys 1 to 6, right-click swaps hammer and chisel) to change tools. Click
## the forge or press Space to put the piece in the fire and take it out again.
##
## Grade rules (MINIGAME_INTERFACE.md): grade never touches the score. A lower-grade hammer or
## chisel moves less metal per blow and lands mistimed blows further off; a lower-grade anvil has
## a tighter timing window; a Low forge cools faster and reheats slower. The ring's centre is
## always drawn exactly where the blow would land right now, so every sway is visible.

signal blow_struck(info: Dictionary)

const CUES_DIR := "res://features/crafting/minigames/forging/cues/"
const DESIGNS: Array[StringName] = [&"hammer", &"chisel"]
const WEIGHTS: Array[StringName] = [&"light", &"standard", &"heavy"]

var cfg: ForgingConfig
var wp: ForgingWorkpiece
var shape_name: StringName

## Tool rack: six slots (hammer light/standard/heavy, chisel light/standard/heavy). Each slot is
## {design, weight, implement (CraftImplement or null), material, available, burnt, scorch, why}.
var slots: Array[Dictionary] = []
var current_slot: int = -1

## Aim point in grid units (cell x spans [x, x + 1)).
var aim: Vector2 = Vector2(-10, -10)
var temperature: float = 0.0
var in_forge: bool = false
## Seconds the piece has been in the fire this visit.
var fire_seconds: float = 0.0

var ring_phase: float = 0.0
## True until the ring has closed once since the last blow (no "late" side yet).
var ring_fresh: bool = true

var blows: int = 0
var blows_on_time: int = 0
var reheats: int = 0
var message: String = ""
var _message_time: float = 0.0
var _chimed: bool = false
var _offset_angle0: float = 0.0
var _band_min: float = 900.0
var _band_max: float = 1150.0
var _half_below: float = 800.0
var _burn_above: float = 1250.0
var _cool_rate: float = 25.0
var _heat_rate: float = 125.0
var _window: float = 0.2

# Placeholder effects, all advanced by the minigame clock.
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _flash: Dictionary = {}
var _shake: float = 0.0
var _vis_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _done_button: Button
var _layout: Dictionary = {}


# --- Contract ----------------------------------------------------------------------------------

func _start() -> void:
	cfg = context.config as ForgingConfig
	if cfg == null:
		cfg = load("res://data/config/crafting/forging.tres")
	CraftAudio.register_cues(CUES_DIR)
	_rng.seed = context.rng_seed
	_offset_angle0 = _rng.randf() * TAU
	shape_name = context.step.params.get("shape", cfg.fallback_shape) if context.step != null else cfg.fallback_shape
	if not cfg.shapes.has(shape_name):
		shape_name = cfg.fallback_shape
	wp = ForgingWorkpiece.from_rows(cfg.shape_rows(shape_name), cfg.billet_spare_share, cfg.flat_thickness)

	var mat := context.material
	if mat != null:
		_band_min = mat.value(&"forge_band_min", _band_min)
		_band_max = mat.value(&"forge_band_max", _band_max)
		_half_below = mat.value(&"forge_half_below", _half_below)
		_burn_above = mat.value(&"forge_burn_above", _burn_above)
	var forge := context.implement(&"forge")
	_cool_rate = (_band_max - _band_min) / maxf(0.1, forge.by_power(cfg.cool_seconds_high, cfg.cool_seconds_low))
	_heat_rate = (_band_max - _band_min) / maxf(0.1, forge.by_power(cfg.reheat_seconds_high, cfg.reheat_seconds_low))
	_window = context.implement(&"anvil").by_precision(cfg.timing_window_best, cfg.timing_window_worst)
	temperature = cfg.start_temperature if cfg.start_temperature > 0.0 else _band_max

	_build_rack()
	for i in slots.size():
		if slots[i].design == &"hammer" and slots[i].available:
			if current_slot < 0 or slots[i].weight == &"standard":
				current_slot = i
	if current_slot < 0:
		current_slot = 1
	_build_ui()
	play_sound(&"forge_start")


func _tick(dt: float) -> void:
	_vis_time += dt
	if in_forge:
		temperature = minf(temperature + _heat_rate * dt, _burn_above + 150.0)
		fire_seconds += dt
		if fire_seconds > cfg.burn_seconds_in_forge:
			play_sound(&"forge_burn")
			fail(&"burned", "The piece was left in the fire too long and burned.")
			return
	else:
		temperature = maxf(20.0, temperature - _cool_rate * dt)
		ring_phase += dt
		var close := ring_close_seconds()
		while ring_phase >= close:
			ring_phase -= close
			ring_fresh = false
	_tick_effects(dt)
	if _message_time > 0.0:
		_message_time -= dt
		if _message_time <= 0.0:
			message = ""
	queue_redraw()


func _guide_lines() -> Array[String]:
	var lines: Array[String] = [
		"Forging: match the glowing outline. The match % is always shown; press Done when happy.",
		"Hover the anvil to aim. Click as the ring closes: an on-time blow lands exactly on the aim.",
		"Hammer: hit the side of a thick lump to push its extra metal that way; hit its centre to spread it four ways. Flat cells (1.0) do not move.",
		"Chisel: cuts metal out of a cell. Push the spare metal off the end of the piece, then cut it away.",
		"Working heat %d to %d. Below %d metal moves half as far. Click the forge or press Space to reheat; more than %d s in the fire burns the piece." % [
			roundi(_band_min), roundi(_band_max), roundi(_half_below), roundi(cfg.burn_seconds_in_forge)],
		"Tools: keys 1 to 6 or click the rack; right-click swaps hammer and chisel. Light tools are precise but weak and burn on hot work; heavy tools move three cells at once.",
		"Cutting below %d%% of the metal the shape needs is an F. Done below %d%% match is an F." % [
			roundi(cfg.min_mass_share * 100.0), roundi(cfg.match_for_zero_precision * 100.0)],
	]
	return lines


# --- Player actions (public so scripted players can call them) ---------------------------------

## Aims at a point in grid units.
func aim_at(point: Vector2) -> void:
	aim = point


## Aims at a cell, `toward` it by `lean` cells from its centre (0 = the centre).
func aim_at_cell(cell: Vector2i, toward: Vector2i = Vector2i.ZERO, lean: float = 0.3) -> void:
	aim = Vector2(cell) + Vector2(0.5, 0.5) + Vector2(toward) * lean


func select_slot(index: int) -> bool:
	if index < 0 or index >= slots.size() or index == current_slot:
		return index == current_slot
	if not slots[index].available or slots[index].burnt:
		_say(slots[index].why if not slots[index].burnt else "That tool burned.")
		return false
	current_slot = index
	ring_phase = 0.0
	ring_fresh = true
	play_sound(&"forge_tool_pick")
	return true


## Picks the tool of a design and weight ("hammer", "standard").
func select_tool(design: StringName, weight: StringName = &"standard") -> bool:
	return select_slot(slot_index(design, weight))


func slot_index(design: StringName, weight: StringName) -> int:
	return DESIGNS.find(design) * 3 + WEIGHTS.find(weight)


## Swaps between hammer and chisel of the same weight (right-click).
func swap_design() -> void:
	var s := current()
	var other: StringName = &"chisel" if s.design == &"hammer" else &"hammer"
	if not select_tool(other, s.weight):
		for w in WEIGHTS:
			if select_tool(other, w):
				return


func current() -> Dictionary:
	return slots[current_slot]


## Puts the piece in the fire, or takes it out.
func toggle_forge() -> void:
	if not accepting_input():
		return
	if in_forge:
		take_out()
	else:
		put_in_forge()


func put_in_forge() -> void:
	if not accepting_input() or in_forge:
		return
	in_forge = true
	fire_seconds = 0.0
	reheats += 1
	play_sound(&"forge_reheat")


func take_out() -> void:
	if not accepting_input() or not in_forge:
		return
	in_forge = false
	ring_phase = 0.0
	ring_fresh = true
	play_sound(&"forge_take_out")


## Strikes with the current tool at the ring's current landing point. Returns a dictionary
## describing the blow (empty if no blow was struck).
func strike() -> Dictionary:
	if not accepting_input():
		return {}
	if in_forge:
		_say("Take the piece out of the fire first (Space or click the forge).")
		return {}
	var slot := current()
	if not slot.available or slot.burnt:
		_say("That tool cannot be used.")
		return {}
	if not spend_stamina_for(StringName("blow_%s" % slot.weight)):
		_say("Out of breath: wait a moment for working stamina.")
		play_sound(&"forge_tired")
		return {}
	var err := timing_error_now()
	var on_time := err <= _window * 0.5
	var land := landing_point_now()
	var cell := Vector2i(floori(land.x), floori(land.y))
	var dir := push_direction(land)
	var heat := heat_share()
	var mat: CraftMaterialDef = slot.material
	var imp: CraftImplement = slot.implement
	var force := mat.force_per_action if mat != null else 1.0
	if context.material != null and context.material.resistant_stock and mat != null:
		force *= mat.force_on_resistant_stock
	var power := (imp.power if imp != null else 1.0) * force * heat
	var wide := mat != null and mat.area >= cfg.wide_area_from
	var info := {"design": slot.design, "weight": slot.weight, "cell": cell, "dir": dir,
		"on_time": on_time, "timing_error": err, "landing": land, "heat": heat, "moved": 0.0, "cut": 0.0}

	blows += 1
	if on_time:
		blows_on_time += 1
	ring_phase = 0.0
	ring_fresh = true

	if not wp.in_grid(cell):
		play_sound(&"forge_miss")
		_popup("Missed", land, Color(0.75, 0.75, 0.8))
	elif slot.design == &"hammer":
		var r := wp.hammer(cell, dir, cfg.metal_moved_per_blow * power, wide)
		info.moved = r.moved
		info.to = r.to
		if r.moved > 0.0:
			play_sound(&"forge_ring_bright" if on_time and heat >= 0.999 else &"forge_ring_dull")
			for c in r.to:
				_flash[c] = 0.25
		else:
			play_sound(&"forge_thud")
		_sparks_at(land, 6 + roundi(10.0 * power) if r.moved > 0.0 else 3, heat)
		_shake = maxf(_shake, 3.0 + 5.0 * force)
	else:
		var r := wp.chisel(cell, cfg.metal_cut_per_blow * power, wide)
		info.cut = r.cut
		info.needed = r.needed
		play_sound(&"forge_chisel" if r.cut > 0.0 else &"forge_thud")
		_sparks_at(land, 4 if r.cut > 0.0 else 2, heat)
		_shake = maxf(_shake, 2.0 + 2.0 * force)
		if r.cut > 0.0:
			_flash[cell] = 0.25
	if wp.in_grid(cell):
		_popup("Clean!" if on_time else "Off", land, Color(1.0, 0.85, 0.35) if on_time else Color(0.85, 0.55, 0.45))

	_scorch(slot)
	blow_struck.emit(info)
	if wp.total_mass() < cfg.min_mass_share * wp.target_mass - ForgingWorkpiece.EPS:
		play_sound(&"forge_fail")
		fail(&"cut_too_much", "Too much metal was cut away to make the shape.")
		return info
	var m := wp.match_ratio()
	if not _chimed and m >= cfg.chime_match:
		_chimed = true
		play_sound(&"forge_match_chime")
	return info


## Ends the step (the Done button).
func finish() -> void:
	if not accepting_input():
		return
	var m := wp.match_ratio()
	add_note("Shape match: %d%%" % roundi(m * 100.0))
	add_note("Blows on time: %d of %d" % [blows_on_time, blows])
	if wp.cut_needed > 0.01:
		add_note("Metal cut that the shape needed: %d%%" % roundi(100.0 * wp.cut_needed / wp.target_mass))
	if m < cfg.match_for_zero_precision:
		play_sound(&"forge_fail")
		fail(&"unfinished", "The piece was nowhere near the shape.")
		return
	play_sound(&"forge_done")
	complete(precision_now())


# --- Readouts (also what the screen draws) ----------------------------------------------------

## Precision the piece would score if Done were pressed now.
func precision_now() -> float:
	var span := maxf(0.0001, cfg.match_for_full_precision - cfg.match_for_zero_precision)
	var p := clampf((wp.match_ratio() - cfg.match_for_zero_precision) / span, 0.0, 1.0)
	p -= cfg.cut_needed_penalty * wp.cut_needed / maxf(0.0001, wp.target_mass)
	return clampf(p, 0.0, 1.0)


## Metal a blow of a tool would move or cut right now (power x force x heat).
func blow_amount(design: StringName, weight: StringName = &"standard") -> float:
	var slot := slots[slot_index(design, weight)]
	var mat: CraftMaterialDef = slot.material
	var imp: CraftImplement = slot.implement
	var force := mat.force_per_action if mat != null else 1.0
	if context.material != null and context.material.resistant_stock and mat != null:
		force *= mat.force_on_resistant_stock
	var per := cfg.metal_moved_per_blow if design == &"hammer" else cfg.metal_cut_per_blow
	return per * (imp.power if imp != null else 1.0) * force * heat_share()


func ring_close_seconds() -> float:
	return cfg.ring_close_seconds(current().weight) if current_slot >= 0 else cfg.ring_close_seconds_standard


## Seconds until the ring next closes.
func time_to_close() -> float:
	return ring_close_seconds() - ring_phase


## Seconds between now and the nearest ring closing (only the coming one right after a blow).
func timing_error_now() -> float:
	var to_close := time_to_close()
	return to_close if ring_fresh else minf(to_close, ring_phase)


## The timing window (seconds around the closing that count as on time).
func timing_window() -> float:
	return _window


## How far (in cells) the current tool lands a blow at the worst timing.
func max_offset_cells() -> float:
	var slot := current()
	var imp: CraftImplement = slot.implement
	var off := imp.by_precision(cfg.mistimed_offset_best, cfg.mistimed_offset_worst) if imp != null else cfg.mistimed_offset_best
	var mat: CraftMaterialDef = slot.material
	if mat != null:
		off *= sqrt(maxf(0.05, mat.fine_control))
		if not mat.safe_on_hot_work and mat.ignite_seconds > 0.0:
			off *= 1.0 + cfg.scorch_offset_growth * clampf(slot.scorch / mat.ignite_seconds, 0.0, 1.0)
	return off


## Where a blow would land if struck now: the aim plus the visible offset of a mistimed blow.
## The ring is drawn centred here, so the player always sees it.
func landing_point_now() -> Vector2:
	var err := timing_error_now()
	var share := clampf((err - _window * 0.5) / maxf(0.001, cfg.mistimed_full_offset_seconds), 0.0, 1.0)
	if share <= 0.0:
		return aim
	var angle := _offset_angle0 + cfg.offset_turn_per_second * elapsed()
	return aim + Vector2.from_angle(angle) * max_offset_cells() * share


## Which way a hammer blow landing at `point` pushes: toward the side of the cell that was hit,
## or ZERO (spread) near the centre.
func push_direction(point: Vector2) -> Vector2i:
	var cell := Vector2(floorf(point.x), floorf(point.y))
	var d := point - cell - Vector2(0.5, 0.5)
	if maxf(absf(d.x), absf(d.y)) < cfg.spread_zone_cells:
		return Vector2i.ZERO
	if absf(d.x) >= absf(d.y):
		return Vector2i(1 if d.x > 0.0 else -1, 0)
	return Vector2i(0, 1 if d.y > 0.0 else -1)


## Share of a full blow that lands at the current heat (1 in the working band).
func heat_share() -> float:
	if temperature >= _band_min:
		return 1.0
	var span := maxf(1.0, _band_min - _half_below)
	if temperature >= _half_below:
		return lerpf(cfg.cold_share_at_half, 1.0, (temperature - _half_below) / span)
	return clampf(cfg.cold_share_at_half * (temperature - (_half_below - span)) / span, 0.0, 1.0)


func band() -> Vector2:
	return Vector2(_band_min, _band_max)


func cooling_per_second() -> float:
	return _cool_rate


func heating_per_second() -> float:
	return _heat_rate


# --- Tool rack -------------------------------------------------------------------------------

func _build_rack() -> void:
	slots.clear()
	var rules := context.rules
	for design in DESIGNS:
		var handed: CraftImplement = context.implement(design)
		var handed_weight: StringName = &"standard"
		if handed.material != null:
			handed_weight = handed.material.weight_class
		for weight in WEIGHTS:
			var mat := _material_for_weight(weight)
			var slot := {"design": design, "weight": weight, "implement": null, "material": mat,
				"available": false, "burnt": false, "scorch": 0.0, "why": ""}
			if weight == handed_weight and not handed.missing:
				slot.implement = handed
				slot.material = handed.material if handed.material != null else mat
				slot.available = true
			elif mat != null:
				var item_id := StringName("%s_%s" % [mat.id, design])
				var grade := CraftGrade.NONE
				if context.practice and cfg.practice_offers_all_weights:
					grade = handed.grade if not handed.missing else CraftGrade.S
				elif context.store != null:
					var stacks := context.store.stacks(item_id)
					if not stacks.is_empty():
						grade = stacks[0].grade
				if grade != CraftGrade.NONE:
					var imp := CraftImplements.tool(rules, design, item_id, grade)
					imp.material = mat
					imp.display_name = "%s %s" % [mat.display_name, design]
					slot.implement = imp
					slot.available = true
				else:
					slot.why = "Rascal has no %s %s." % [mat.display_name, design]
			if weight == handed_weight and handed.missing:
				# Tests with no tools at all still get a neutral standard tool.
				slot.implement = handed
				slot.available = true
			slots.append(slot)


func _material_for_weight(weight: StringName) -> CraftMaterialDef:
	if context.rules == null or context.rules.materials == null:
		return null
	for m in context.rules.materials.materials:
		if m.weight_class == weight:
			return m
	return null


func _scorch(slot: Dictionary) -> void:
	var mat: CraftMaterialDef = slot.material
	if mat == null or mat.safe_on_hot_work or temperature <= mat.safe_temperature:
		return
	slot.scorch += cfg.hot_contact_seconds_per_blow
	if slot.scorch >= mat.ignite_seconds:
		slot.burnt = true
		play_sound(&"forge_tool_burn")
		add_note("The %s caught fire on the hot metal." % (slot.implement as CraftImplement).display_name)
		_say("The %s caught fire!" % (slot.implement as CraftImplement).display_name)
		for i in slots.size():
			if slots[i].available and not slots[i].burnt and slots[i].design == slot.design:
				current_slot = i
				break
	else:
		play_sound(&"forge_scorch")
		_say("Scorching! Light tools are for cooler metal.")


# --- Input ------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if event is InputEventMouseMotion:
		var g := screen_to_grid(event.position)
		if _on_anvil(event.position):
			aim_at(g)
	elif event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _layout.has("forge") and (_layout.forge as Rect2).has_point(pos):
				toggle_forge()
			elif _rack_slot_at(pos) >= 0:
				select_slot(_rack_slot_at(pos))
			elif _on_anvil(pos):
				aim_at(screen_to_grid(pos))
				strike()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			swap_design()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			for k in range(1, slots.size()):
				if select_slot(posmod(current_slot + step * k, slots.size())):
					break
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if CraftMinigame.is_space_press(event):
		toggle_forge()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode - KEY_1
		if k >= 0 and k < slots.size():
			select_slot(k)
			get_viewport().set_input_as_handled()


func _say(text: String) -> void:
	message = text
	_message_time = 2.5


# --- Layout and drawing (placeholder art) -----------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	_done_button = Button.new()
	_done_button.text = "Done"
	_done_button.focus_mode = Control.FOCUS_NONE
	_done_button.custom_minimum_size = Vector2(200, 44)
	_done_button.add_theme_font_size_override("font_size", 20)
	_done_button.pressed.connect(finish)
	add_child(_done_button)
	resized.connect(_relayout)
	_relayout()


func _relayout() -> void:
	var s := size if size.x > 10.0 else Vector2(1280, 620)
	var left := 200.0
	var right := 250.0
	var top := 70.0
	var cell := floorf(minf((s.x - left - right - 60.0) / wp.columns, (s.y - top - 70.0) / wp.rows))
	cell = maxf(cell, 16.0)
	var grid_size := Vector2(wp.columns, wp.rows) * cell
	var origin := Vector2(left + 30.0 + (s.x - left - right - 60.0 - grid_size.x) * 0.5, top + 10.0)
	_layout = {
		"cell": cell,
		"origin": origin,
		"anvil": Rect2(origin - Vector2(14, 14), grid_size + Vector2(28, 28)),
		"forge": Rect2(Vector2(20, top + 40.0), Vector2(left - 30.0, 220.0)),
		"rack": Rect2(Vector2(s.x - right + 10.0, top), Vector2(right - 20.0, 300.0)),
		"gauge": Rect2(Vector2(20, top + 320.0), Vector2(left - 30.0, 26.0)),
	}
	if _done_button != null:
		_done_button.position = Vector2(s.x - right + 10.0 + (right - 20.0 - 200.0) * 0.5, s.y - 70.0)


func screen_to_grid(pos: Vector2) -> Vector2:
	if _layout.is_empty():
		return Vector2(-10, -10)
	return (pos - (_layout.origin as Vector2)) / float(_layout.cell)


func grid_to_screen(g: Vector2) -> Vector2:
	return (_layout.origin as Vector2) + g * float(_layout.cell)


func _on_anvil(pos: Vector2) -> bool:
	return _layout.has("anvil") and (_layout.anvil as Rect2).has_point(pos)


func _rack_slot_rect(i: int) -> Rect2:
	var r: Rect2 = _layout.rack
	var w := (r.size.x - 10.0) / 3.0
	var row := i / 3
	var col := i % 3
	return Rect2(r.position + Vector2(col * (w + 5.0), 26.0 + row * 112.0), Vector2(w, 100.0))


func _rack_slot_at(pos: Vector2) -> int:
	if not _layout.has("rack"):
		return -1
	for i in slots.size():
		if _rack_slot_rect(i).has_point(pos):
			return i
	return -1


func _heat_colour(t: float) -> Color:
	# Dull grey-red when cold, through cherry and orange, to yellow-white near burning.
	var stops := [[400.0, Color(0.32, 0.30, 0.30)], [_half_below, Color(0.55, 0.12, 0.08)],
		[_band_min, Color(0.80, 0.22, 0.06)], [_band_max, Color(1.0, 0.62, 0.12)],
		[_burn_above, Color(1.0, 0.95, 0.70)]]
	if t <= stops[0][0]:
		return stops[0][1]
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			var a: float = stops[i - 1][0]
			var b: float = stops[i][0]
			return (stops[i - 1][1] as Color).lerp(stops[i][1], (t - a) / maxf(1.0, b - a))
	return stops[-1][1]


func _draw() -> void:
	if wp == null or _layout.is_empty():
		return
	var font := get_theme_default_font()
	var s := size if size.x > 10.0 else Vector2(1280, 620)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.075, 0.065, 0.07))
	var shake := Vector2.ZERO
	if _shake > 0.0:
		shake = Vector2(sin(_vis_time * 91.0), cos(_vis_time * 77.0)) * _shake
	var cell: float = _layout.cell
	var origin: Vector2 = (_layout.origin as Vector2) + shake

	# Header: shape, match, time.
	var m := wp.match_ratio()
	var title := "Forge: %s" % String(shape_name).replace("_", " ").capitalize()
	draw_string(font, Vector2(20, 30), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.9, 0.85))
	var match_col := Color(0.6, 0.6, 0.65).lerp(Color(1.0, 0.85, 0.3), clampf((m - cfg.match_for_zero_precision) / maxf(0.01, cfg.match_for_full_precision - cfg.match_for_zero_precision), 0.0, 1.0))
	draw_string(font, Vector2(s.x * 0.5 - 90.0, 34), "Match %d%%" % roundi(m * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, match_col)
	var t_col := Color(0.85, 0.85, 0.9) if elapsed() <= context.par_seconds else Color(1.0, 0.6, 0.5)
	draw_string(font, Vector2(s.x - 240.0, 30), "Time %.1f / par %d s" % [elapsed(), roundi(context.par_seconds)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, t_col)
	draw_string(font, Vector2(s.x - 240.0, 50), "Speed so far %d%%   Precision %d%%" % [roundi(speed_score_now() * 100.0), roundi(precision_now() * 100.0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.72, 0.78))

	# Anvil.
	var anvil: Rect2 = _layout.anvil
	anvil.position += shake
	draw_rect(Rect2(anvil.position + Vector2(anvil.size.x * 0.3, anvil.size.y), Vector2(anvil.size.x * 0.4, 30.0)), Color(0.16, 0.16, 0.18))
	draw_rect(anvil, Color(0.22, 0.22, 0.25))
	draw_rect(anvil.grow(-4.0), Color(0.27, 0.27, 0.30))

	# Metal and outline.
	var piece_col := _heat_colour(temperature if not in_forge else 20.0)
	for y in wp.rows:
		for x in wp.columns:
			var c := Vector2i(x, y)
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			var amount := wp.at(c)
			var tgt := wp.is_target(c)
			if tgt:
				draw_rect(r.grow(-1.0), Color(0.36, 0.33, 0.30, 0.55))
			if amount > 0.001 and not in_forge:
				var fill := clampf(amount / wp.flat, 0.0, 1.0)
				var col := piece_col
				var inner := r.grow(-cell * 0.5 * (1.0 - sqrt(fill)) - 1.0)
				draw_rect(inner, col)
				if amount > wp.flat + 0.05:
					# Thick (excess) metal: a raised lump that grows with the extra metal.
					var extra := amount - wp.flat
					var lump := r.grow(-cell * 0.5 * (1.0 - clampf(0.35 + 0.3 * extra, 0.35, 0.9)))
					draw_rect(lump.grow(2.0), col.darkened(0.45))
					draw_rect(lump, col.lightened(0.25 + 0.1 * minf(extra, 2.0)))
					draw_string(font, r.position + Vector2(3, cell - 4), "+%.1f" % extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.05, 0.02))
				if not tgt:
					# Spill outside the outline: hatched.
					for k in 3:
						var a := r.position + Vector2(k * cell / 3.0, cell)
						draw_line(a, a + Vector2(cell / 3.0, -cell), Color(0.95, 0.3, 0.25, 0.8), 2.0)
			if _flash.has(c):
				draw_rect(r, Color(1, 1, 0.8, 0.6 * float(_flash[c]) / 0.25))
	_draw_outline(origin, cell)

	# Aim ring, landing point and push preview.
	if not in_forge and running and wp.in_grid(Vector2i(floori(aim.x), floori(aim.y))):
		_draw_ring(origin, cell)

	# Forge.
	_draw_forge(font)
	# Tool rack.
	_draw_rack(font)
	# Stamina.
	if context.stamina != null and not context.practice:
		var sr := Rect2(Vector2(20, s.y - 46.0), Vector2(170, 12))
		draw_rect(sr, Color(0.15, 0.15, 0.2))
		draw_rect(Rect2(sr.position, Vector2(sr.size.x * clampf(context.stamina.current / maxf(1.0, context.stamina.capacity()), 0.0, 1.0), sr.size.y)), Color(0.35, 0.6, 1.0))
		draw_string(font, sr.position + Vector2(0, -4), "Working stamina", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.8, 0.9))

	# Effects.
	for sp in _sparks:
		var p := origin + (sp.pos as Vector2) * cell
		draw_circle(p, 2.0, Color(1.0, 0.8 + 0.2 * sp.life, 0.4, clampf(sp.life * 2.0, 0.0, 1.0)))
	for pu in _popups:
		var p := origin + (pu.pos as Vector2) * cell + Vector2(-20, -18 - 30.0 * (1.0 - pu.life))
		var col: Color = pu.colour
		col.a = clampf(pu.life * 1.5, 0.0, 1.0)
		draw_string(font, p, pu.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	if message != "":
		draw_string(font, Vector2(s.x * 0.5 - 260.0, s.y - 20.0), message, HORIZONTAL_ALIGNMENT_LEFT, 520, 16, Color(1.0, 0.75, 0.5))
	if m >= cfg.match_for_full_precision:
		draw_string(font, Vector2(s.x - 240.0, s.y - 84.0), "Shape matched!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.85, 0.3))


func _draw_outline(origin: Vector2, cell: float) -> void:
	var col := Color(1.0, 0.92, 0.55, 0.65 + 0.25 * sin(_vis_time * 3.0))
	for y in wp.rows:
		for x in wp.columns:
			var c := Vector2i(x, y)
			if not wp.is_target(c):
				continue
			var p := origin + Vector2(x, y) * cell
			if not wp.is_target(c + Vector2i.UP):
				draw_line(p, p + Vector2(cell, 0), col, 2.0)
			if not wp.is_target(c + Vector2i.DOWN):
				draw_line(p + Vector2(0, cell), p + Vector2(cell, cell), col, 2.0)
			if not wp.is_target(c + Vector2i.LEFT):
				draw_line(p, p + Vector2(0, cell), col, 2.0)
			if not wp.is_target(c + Vector2i.RIGHT):
				draw_line(p + Vector2(cell, 0), p + Vector2(cell, cell), col, 2.0)


func _draw_ring(origin: Vector2, cell: float) -> void:
	var land := landing_point_now()
	var land_px := origin + land * cell
	var aim_px := origin + aim * cell
	var close := ring_close_seconds()
	var share := clampf(time_to_close() / close, 0.0, 1.0)
	var on_time := timing_error_now() <= _window * 0.5
	var ring_col := Color(1.0, 0.85, 0.3) if on_time else Color(0.85, 0.88, 1.0, 0.85)
	var radius := cell * (0.18 + 1.1 * share)
	# The window: the ring is "on time" while inside this faint circle.
	draw_arc(aim_px, cell * (0.18 + 1.1 * (_window * 0.5 / close)), 0, TAU, 32, Color(1.0, 0.85, 0.3, 0.35), 1.5)
	draw_arc(land_px, radius, 0, TAU, 40, ring_col, 3.0 if on_time else 2.0)
	# Aim cross, and a line to where the blow would land if struck now (the visible sway).
	draw_line(aim_px - Vector2(6, 0), aim_px + Vector2(6, 0), Color(1, 1, 1, 0.8), 1.5)
	draw_line(aim_px - Vector2(0, 6), aim_px + Vector2(0, 6), Color(1, 1, 1, 0.8), 1.5)
	if land.distance_to(aim) > 0.02:
		draw_line(aim_px, land_px, Color(1.0, 0.5, 0.4, 0.8), 1.5)
	draw_circle(land_px, 3.5, ring_col)
	# Preview: which cell(s) the metal goes to.
	var c := Vector2i(floori(land.x), floori(land.y))
	if not wp.in_grid(c):
		return
	var slot := current()
	var cell_rect := Rect2(origin + Vector2(c) * cell, Vector2(cell, cell))
	if slot.design == &"chisel":
		draw_rect(cell_rect.grow(-2.0), Color(0.6, 0.9, 1.0, 0.9), false, 2.0)
		draw_line(cell_rect.position + Vector2(4, 4), cell_rect.end - Vector2(4, 4), Color(0.6, 0.9, 1.0, 0.7), 2.0)
		return
	var dir := push_direction(land)
	var centre := cell_rect.get_center()
	var arrow_col := Color(1.0, 0.95, 0.6, 0.9) if wp.excess(c) > 0.0 else Color(0.6, 0.6, 0.6, 0.6)
	if dir == Vector2i.ZERO:
		for d in ForgingWorkpiece.DIRS:
			_arrow(centre, centre + Vector2(d) * cell * 0.7, arrow_col)
	else:
		_arrow(centre, centre + Vector2(dir) * cell * 0.9, arrow_col)


func _arrow(a: Vector2, b: Vector2, col: Color) -> void:
	draw_line(a, b, col, 3.0)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([b + d * 6.0, b - d * 6.0 + n * 6.0, b - d * 6.0 - n * 6.0]), col)


func _draw_forge(font: Font) -> void:
	var r: Rect2 = _layout.forge
	draw_rect(r, Color(0.2, 0.15, 0.13))
	var mouth := Rect2(r.position + Vector2(14, 40), Vector2(r.size.x - 28, r.size.y - 80))
	var flicker := 0.5 + 0.5 * sin(_vis_time * 11.0) * sin(_vis_time * 7.3)
	var fire := Color(0.9, 0.35, 0.08).lerp(Color(1.0, 0.7, 0.2), flicker * (1.0 if in_forge else 0.35))
	draw_rect(mouth, Color(0.08, 0.05, 0.04))
	draw_rect(Rect2(mouth.position + Vector2(0, mouth.size.y * 0.55), Vector2(mouth.size.x, mouth.size.y * 0.45)), fire)
	if in_forge:
		draw_rect(Rect2(mouth.get_center() - Vector2(40, 10), Vector2(80, 20)), _heat_colour(temperature))
		var share := clampf(fire_seconds / cfg.burn_seconds_in_forge, 0.0, 1.0)
		var bar := Rect2(r.position + Vector2(14, r.size.y - 30), Vector2(r.size.x - 28, 10))
		draw_rect(bar, Color(0.15, 0.1, 0.1))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), Color(1.0, 0.3 + 0.5 * (1.0 - share), 0.1))
		draw_string(font, bar.position + Vector2(0, -4), "In the fire: burns at %d s" % roundi(cfg.burn_seconds_in_forge), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.8, 0.6))
	draw_string(font, r.position + Vector2(14, 26), "Forge (Space)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.85, 0.75))
	draw_string(font, r.position + Vector2(14, r.size.y + 18), "Click to %s" % ("take out" if in_forge else "reheat"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.75, 0.7))

	# Temperature gauge with the working band.
	var g: Rect2 = _layout.gauge
	var lo := 400.0
	var hi := _burn_above + 150.0
	var x_of := func(t: float) -> float: return g.position.x + g.size.x * clampf((t - lo) / (hi - lo), 0.0, 1.0)
	draw_rect(g, Color(0.12, 0.12, 0.14))
	draw_rect(Rect2(Vector2(x_of.call(_half_below), g.position.y), Vector2(x_of.call(_band_min) - x_of.call(_half_below), g.size.y)), Color(0.5, 0.35, 0.15, 0.6))
	draw_rect(Rect2(Vector2(x_of.call(_band_min), g.position.y), Vector2(x_of.call(_band_max) - x_of.call(_band_min), g.size.y)), Color(0.3, 0.6, 0.3, 0.8))
	draw_rect(Rect2(Vector2(x_of.call(_burn_above), g.position.y), Vector2(g.end.x - x_of.call(_burn_above), g.size.y)), Color(0.7, 0.2, 0.15, 0.8))
	var tx: float = x_of.call(temperature)
	draw_line(Vector2(tx, g.position.y - 4), Vector2(tx, g.end.y + 4), Color.WHITE, 3.0)
	draw_string(font, g.position + Vector2(0, -6), "Heat %d (work %d to %d)" % [roundi(temperature), roundi(_band_min), roundi(_band_max)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _heat_colour(temperature).lightened(0.3))
	if not in_forge and temperature < _band_min:
		draw_string(font, g.position + Vector2(0, g.size.y + 16), "Cooling: blows move %d%%" % roundi(heat_share() * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.6, 0.4))


func _draw_rack(font: Font) -> void:
	var r: Rect2 = _layout.rack
	draw_string(font, r.position + Vector2(0, 14), "Tools (1 to 6, right-click swaps)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.8, 0.85))
	for i in slots.size():
		var slot := slots[i]
		var sr := _rack_slot_rect(i)
		var bg := Color(0.17, 0.17, 0.2)
		if i == current_slot:
			bg = Color(0.32, 0.28, 0.18)
		draw_rect(sr, bg)
		if i == current_slot:
			draw_rect(sr, Color(1.0, 0.85, 0.3), false, 2.0)
		var usable: bool = slot.available and not slot.burnt
		var tint := Color(0.85, 0.85, 0.9) if usable else Color(0.4, 0.4, 0.45)
		# Icon: a hammer head or a chisel, sized by weight.
		var w_scale := {&"light": 0.7, &"standard": 1.0, &"heavy": 1.35}[slot.weight] as float
		var c := sr.position + Vector2(sr.size.x * 0.5, 34)
		if slot.design == &"hammer":
			draw_line(c + Vector2(0, -4), c + Vector2(0, 22), Color(0.55, 0.4, 0.25) if usable else tint, 4.0)
			draw_rect(Rect2(c - Vector2(14, 12) * w_scale, Vector2(28, 12) * w_scale), tint)
		else:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -16) * w_scale, c + Vector2(4, -16) * w_scale, c + Vector2(4, 12) * w_scale, c + Vector2(0, 20) * w_scale, c + Vector2(-4, 12) * w_scale]), tint)
		draw_string(font, sr.position + Vector2(4, 14), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.7, 0.75))
		var label: String = String(slot.weight).capitalize()
		var mat: CraftMaterialDef = slot.material
		if mat != null:
			label = mat.display_name
		draw_string(font, sr.position + Vector2(4, sr.size.y - 24), label, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 6, 11, tint)
		var sub := ""
		if slot.burnt:
			sub = "burned"
		elif usable:
			sub = "grade %s" % (slot.implement as CraftImplement).grade_label
		else:
			sub = "not owned"
		draw_string(font, sr.position + Vector2(4, sr.size.y - 8), sub, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 6, 11, tint)
		if mat != null and not mat.safe_on_hot_work and usable and mat.ignite_seconds > 0.0:
			var share := clampf(slot.scorch / mat.ignite_seconds, 0.0, 1.0)
			draw_rect(Rect2(sr.position + Vector2(2, sr.size.y - 4), Vector2((sr.size.x - 4) * share, 3)), Color(1.0, 0.4, 0.1))
	var cur := current()
	var imp: CraftImplement = cur.implement
	var lines := PackedStringArray()
	if imp != null:
		lines.append("%s (%s)" % [imp.display_name, imp.grade_label])
		lines.append("Moves %.2f per blow, ring %.2f s" % [cfg.metal_moved_per_blow * imp.power * ((cur.material as CraftMaterialDef).force_per_action if cur.material != null else 1.0), ring_close_seconds()])
		lines.append("On-time window %.2f s (anvil)" % _window)
		lines.append("Mistimed blows land up to %.2f off" % max_offset_cells())
	var y := r.position.y + 26.0 + 2.0 * 112.0 + 6.0
	for line in lines:
		draw_string(font, Vector2(r.position.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, 12, Color(0.75, 0.75, 0.8))
		y += 16.0


# --- Effects (clock-driven) -------------------------------------------------------------------

func _sparks_at(point: Vector2, count: int, heat: float) -> void:
	for k in count:
		var v := Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(2.0, 6.0) * (0.4 + heat)
		_sparks.append({"pos": point, "vel": v, "life": _rng.randf_range(0.3, 0.7)})


func _popup(text: String, point: Vector2, colour: Color) -> void:
	_popups.append({"text": text, "pos": point, "life": 0.7, "colour": colour})


func _tick_effects(dt: float) -> void:
	for sp in _sparks:
		sp.vel = (sp.vel as Vector2) + Vector2(0, 14.0) * dt
		sp.pos = (sp.pos as Vector2) + (sp.vel as Vector2) * dt
		sp.life -= dt
	_sparks.assign(_sparks.filter(func(sp: Dictionary) -> bool: return sp.life > 0.0))
	for pu in _popups:
		pu.life -= dt
	_popups.assign(_popups.filter(func(pu: Dictionary) -> bool: return pu.life > 0.0))
	for k in _flash.keys():
		_flash[k] -= dt
		if _flash[k] <= 0.0:
			_flash.erase(k)
	_shake = maxf(0.0, _shake - 40.0 * dt)
