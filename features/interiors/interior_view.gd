class_name InteriorView
extends Control
## An illustrated interior you use with the mouse, keyboard, controller or touch: one painted
## background (per variant: day, night...), clickable objects traced by masks (no button boxes),
## a soft gold glow that surrounds the object the cursor means, environmental lights, and the
## click -> flare -> transition into the object's destination. Reusable for any building: give
## it an InteriorDef (data/interiors/*.tres) and route `activated(id)` to destinations.
##
## Layers, bottom to top: art (one painting, or an InteriorLayerSet's layers), cursor glow
## (interior_glow.gdshader), occluders (the layers painted after the lit object, redrawn over its
## glow so the halo never paints over a prop in front of it), environmental lights
## (InteriorLightLayer) and additive light glass, caption, transition fade. The HUD sits above
## this view's layer.
##
## The light has three looks (Stalker, 2026-12-15): near an object it leans toward the cursor
## (brightest on the near edge); with the cursor on the object (or keyboard focus) it runs evenly
## all the way round, like a button; a click pulses it (a swell and a ring running outward).
##
## Input:
##   mouse / touch   hover lights the meant object; click (or tap) uses it
##   arrows / d-pad  move focus spatially; Shift+Tab / ui_focus_next cycle (unless Tab is the
##                   game's pack key, which it is: the HUD keeps it)
##   Enter / Space / E / controller A uses the focused object
##   Esc / right click / controller B during the flare or fade cancels it; otherwise Esc
##                   emits back_requested
## The view never acts on its own: the owner decides what each id opens.

## The lit object changed (&"" = none).
signal target_changed(id: StringName)
## A valid click or accept on `id`: the flare has begun.
signal activation_started(id: StringName)
## The flare and transition finished: open `id`'s destination now. Emitted once per activation.
signal activated(id: StringName)
## The flare or transition was cancelled before it finished.
signal activation_cancelled(id: StringName)
## Esc with nothing in flight.
signal back_requested

enum State { IDLE, FLARE, TRANSITION, REVEAL }
## FADE: the screen fades to dark before the destination opens (a full-screen destination).
## NONE: only the glow fades (the destination opens over the interior: a pack window, a rest).
enum Transition { FADE, NONE }

const GLOW_SHADER := preload("res://features/interiors/interior_glow.gdshader")
const REVEAL_SECONDS := 0.16

var def: InteriorDef
var variant: StringName = &""
var hit: InteriorHitMap
## Objects that may respond; empty = all. Ineligible objects never light or activate.
var eligible: Array[StringName] = []
## id -> Transition. Unlisted ids fade.
var transitions := {}
## While true (a destination screen is open over the interior) the view ignores input.
var input_locked := false:
	set(value):
		input_locked = value
		if value:
			_set_target(&"")
## id -> [label, hint]: captions shown instead of the hotspot's own (the attic names the furnace
## "Forge" in the room, and the next step while crafting).
var caption_overrides := {}
## Where the caption sits from the top (logical px); negative = 3.5 % of the height. The attic
## moves it below its step strip while crafting.
var caption_top := -1.0:
	set(value):
		caption_top = value
		_layout()
## -1 follows AccessibilitySettings; 0 / 1 force it off / on (tests, previews).
var reduced_override := -1

var state: State = State.IDLE
var target: StringName = &""
## True while keyboard / controller focus drives the light (centred on the object).
var keyboard_focus := false

var _pending: StringName = &""
var _timer := 0.0
var _pointer := Vector2(-10000, -10000)  # local
var _art: Texture2D
var _sdf_tex := {}
var _maps := {}
var _slot_a := _empty_slot(&"")
var _slot_b := _empty_slot(&"")
## Seconds into the click pulse (-1: none).
var _pulse_t := -1.0
var _lights: InteriorLightLayer
## Layered interiors: the variant's layers and their textures (same order), the occluder pass
## over the glow, the additive pass (light glass) and which layer the occluders start after.
var _layer_set: InteriorLayerSet
var _layer_tex: Array[Texture2D] = []
var _occluder: Control
var _emission: Control
var _occlude_from := -2
var _glow: ColorRect
var _glow_mat: ShaderMaterial
var _caption: Label
var _caption_hint: Label
var _caption_box: VBoxContainer
var _fade: ColorRect


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	_glow = ColorRect.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glow.material = _glow_mat
	add_child(_glow)
	_occluder = Control.new()
	_occluder.name = "Occluders"
	_occluder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_occluder.draw.connect(_draw_occluders)
	add_child(_occluder)
	# Lights are added (blend add) over the glow and the occluders, so a prop redrawn over the
	# glow keeps the lantern's light on it.
	_lights = InteriorLightLayer.new()
	add_child(_lights)
	_emission = Control.new()
	_emission.name = "Emission"
	_emission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_emission.material = add_mat
	_emission.draw.connect(_draw_emission)
	add_child(_emission)
	_caption_box = VBoxContainer.new()
	_caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_caption_box.add_theme_constant_override("separation", 0)
	add_child(_caption_box)
	# Captions use the theme's label types; their sizes come from the theme (see
	# _apply_caption_sizes), so a theme-wide text size reaches them.
	_caption = Label.new()
	_caption.name = "Caption"
	_caption.theme_type_variation = &"DisplayTitle"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_outline_color", UiTokens.INTERIOR_CAPTION_OUTLINE)
	_caption.add_theme_constant_override("outline_size", UiTokens.INTERIOR_CAPTION_OUTLINE_SIZE)
	_caption_box.add_child(_caption)
	_caption_hint = Label.new()
	_caption_hint.name = "CaptionHint"
	_caption_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_hint.add_theme_color_override("font_outline_color", UiTokens.INTERIOR_CAPTION_OUTLINE)
	_caption_hint.add_theme_constant_override("outline_size", UiTokens.INTERIOR_HINT_OUTLINE_SIZE)
	_caption_box.add_child(_caption_hint)
	_caption_box.modulate.a = 0.0
	_fade = ColorRect.new()
	_fade.color = UiTokens.INTERIOR_FADE
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	add_child(_fade)


func _ready() -> void:
	UiTheme.apply(self)
	resized.connect(_layout)
	_apply_caption_sizes()
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _caption != null:
		_apply_caption_sizes()


## The caption is the theme's DisplayTitle size scaled up a little (it sits over painted art);
## the hint is the theme's body size. Both follow the theme, so text scaling reaches them.
func _apply_caption_sizes() -> void:
	var title := get_theme_font_size(&"font_size", &"DisplayTitle")
	_caption.add_theme_font_size_override("font_size", roundi(title * UiTokens.INTERIOR_CAPTION_SCALE))
	_caption_hint.remove_theme_font_size_override("font_size")


## Caption font sizes in use (tests).
func caption_sizes() -> Vector2i:
	return Vector2i(_caption.get_theme_font_size(&"font_size"), _caption_hint.get_theme_font_size(&"font_size"))


## Shows `p_def` in `p_variant` (default: its first variant).
func setup(p_def: InteriorDef, p_variant: StringName = &"") -> void:
	def = p_def
	_maps.clear()
	_lights.lights = def.lights
	_lights.source_size = Vector2(def.source_size)
	set_variant(p_variant if p_variant != &"" else def.default_variant())


## Switches art, masks and distance maps together (day / night).
func set_variant(p_variant: StringName) -> void:
	if def == null:
		return
	if not def.art.has(p_variant):
		p_variant = def.default_variant()
	variant = p_variant
	_art = load(def.art[variant]) as Texture2D
	_layer_set = def.layers_for(variant)
	# Native prop art is larger than its footprint: draw it smoothly scaled (the project's
	# default filter is nearest, for pixel art), with mipmaps on the layer imports.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _layer_set != null else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_layer_tex.clear()
	if _layer_set != null:
		for l in _layer_set.layers:
			_layer_tex.append(load(l.path) as Texture2D if ResourceLoader.exists(l.path) else null)
	_occlude_from = -2
	if not _maps.has(variant):
		_maps[variant] = InteriorHitMap.load_variant(def, variant)
	hit = _maps[variant]
	_sdf_tex.clear()
	for h in def.hotspots:
		var path := h.glow_sdf_path(variant)
		if not ResourceLoader.exists(path):
			path = h.sdf_path(variant)
		if ResourceLoader.exists(path):
			_sdf_tex[h.id] = load(path)
	_lights.variant = variant
	_bind_slot_textures()
	_layout()
	queue_redraw()


## Where the art sits in this view (local px).
func art_rect() -> Rect2:
	return def.art_rect(size) if def != null else Rect2(Vector2.ZERO, size)


## Logical px per source px.
func art_scale() -> float:
	return art_rect().size.x / float(def.source_size.x) if def != null else 1.0


func to_source(local: Vector2) -> Vector2:
	var r := art_rect()
	return (local - r.position) / art_scale()


func to_local_point(src: Vector2) -> Vector2:
	return art_rect().position + src * art_scale()


func reduced_effects() -> bool:
	if reduced_override >= 0:
		return reduced_override == 1
	return AccessibilitySettings.reduced_effects()


func is_eligible(id: StringName) -> bool:
	return id != &"" and hit != null and hit.has(id) and (eligible.is_empty() or eligible.has(id))


## The object the pointer at `local` means right now (hysteresis against the lit one).
func pick_at(local: Vector2) -> StringName:
	if hit == null:
		return &""
	var cfg := def.glow_config()
	var k := art_scale()
	return hit.pick(to_source(local), cfg.activation_px / k, target, cfg.hysteresis_px / k, eligible)


## Starts using `id`: flare, then transition, then `activated`. False when something is already
## in flight, input is locked, or `id` is not eligible (no double activation).
func activate(id: StringName) -> bool:
	if state != State.IDLE or input_locked or not is_eligible(id):
		return false
	_set_target(id)
	# Suppress every other hover effect: the chosen one at full strength, the old one gone.
	_slot_a.amount = 1.0
	_slot_b.amount = 0.0
	_slot_b.id = &""
	_pending = id
	state = State.FLARE
	_timer = 0.0
	_pulse_t = -1.0 if reduced_effects() else 0.0
	activation_started.emit(id)
	return true


## Cancels a flare or transition in flight. True when there was one.
func cancel_activation() -> bool:
	if state != State.FLARE and state != State.TRANSITION:
		return false
	var id := _pending
	_pending = &""
	state = State.REVEAL
	_timer = 0.0
	_pulse_t = -1.0
	activation_cancelled.emit(id)
	return true


## The pending activation, or &"".
func pending() -> StringName:
	return _pending


## Moves keyboard focus to `id` (lights it from its centre).
func focus_object(id: StringName) -> void:
	if not is_eligible(id) or state != State.IDLE:
		return
	keyboard_focus = true
	_set_target(id)


## Keyboard order: hotspots sorted by focus_order.
func focus_order() -> Array[StringName]:
	var list: Array[InteriorHotspotDef] = def.hotspots.duplicate()
	list.sort_custom(func(a: InteriorHotspotDef, b: InteriorHotspotDef) -> bool: return a.focus_order < b.focus_order)
	var out: Array[StringName] = []
	for h in list:
		if hit != null and hit.has(h.id):
			out.append(h.id)
	return out


## The object whose centre lies best in direction `dir` from the focused one.
func neighbour(from: StringName, dir: Vector2) -> StringName:
	if hit == null:
		return &""
	if from == &"":
		return InteriorHitMap.cycle(focus_order(), &"", 1, eligible)
	var origin := hit.centre(from)
	var best := &""
	var best_score := INF
	for id in focus_order():
		if id == from or not is_eligible(id):
			continue
		var v := hit.centre(id) - origin
		var along := v.dot(dir)
		if along <= 1.0:
			continue
		var across := absf(v.dot(Vector2(-dir.y, dir.x)))
		var score := along + across * 2.0
		if score < best_score:
			best_score = score
			best = id
	return best if best != &"" else from


# --- Frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if def == null:
		return
	var cfg := def.glow_config()
	var reduced := reduced_effects()
	var fade_in := cfg.reduced_fade_seconds if reduced else cfg.fade_in_seconds
	var fade_out := cfg.reduced_fade_seconds if reduced else cfg.fade_out_seconds
	_lights.animate = not reduced
	match state:
		State.FLARE:
			_timer += delta
			# The whole outline lit evenly; the pulse (below) carries the swell.
			_slot_a.flare = 1.0
			if _timer >= (0.05 if reduced else cfg.flare_seconds):
				state = State.TRANSITION
				_timer = 0.0
		State.TRANSITION:
			_timer += delta
			var length := minf(cfg.transition_seconds, 0.12) if reduced else cfg.transition_seconds
			var k := clampf(_timer / maxf(length, 0.001), 0.0, 1.0)
			if transitions.get(_pending, Transition.FADE) == Transition.FADE:
				_fade.modulate.a = k
			_slot_a.amount = 1.0 - k * (0.0 if transitions.get(_pending, Transition.FADE) == Transition.FADE else 1.0)
			if _timer >= length:
				var id := _pending
				_pending = &""
				state = State.REVEAL
				_timer = 0.0
				_set_target(&"")
				_slot_a.amount = 0.0
				_slot_b.amount = 0.0
				activated.emit(id)
		State.REVEAL:
			_timer += delta
			_fade.modulate.a = maxf(0.0, _fade.modulate.a - delta / REVEAL_SECONDS)
			_slot_a.flare = maxf(0.0, _slot_a.flare - delta / REVEAL_SECONDS)
			if _fade.modulate.a <= 0.0:
				state = State.IDLE
				_slot_a.flare = 0.0
				if not keyboard_focus and not input_locked and get_global_rect().has_point(get_global_mouse_position()):
					_set_target(pick_at(_pointer))
		State.IDLE:
			_slot_a.flare = 0.0
	# The click pulse runs on through the transition (a ring of light leaving the outline).
	if _pulse_t >= 0.0:
		_pulse_t += delta
		if _pulse_t >= cfg.pulse_seconds:
			_pulse_t = -1.0
	_slot_a.pulse = clampf(_pulse_t / maxf(cfg.pulse_seconds, 0.001), 0.0001, 1.0) if _pulse_t >= 0.0 else 0.0
	# Hover fades.
	if state == State.IDLE or state == State.REVEAL:
		var want := 1.0 if _slot_a.id != &"" and _slot_a.id == target else 0.0
		_slot_a.amount = move_toward(_slot_a.amount, want, delta / maxf(fade_in if want > 0.0 else fade_out, 0.001))
	_slot_b.amount = move_toward(_slot_b.amount, 0.0, delta / maxf(fade_out, 0.001))
	# Where the light sits.
	var even_rate := delta / maxf(cfg.reduced_fade_seconds if reduced else cfg.even_fade_seconds, 0.001)
	if _slot_a.id != &"":
		if keyboard_focus:
			_slot_a.cursor = hit.centre(_slot_a.id)
			_slot_a.falloff = cfg.focus_falloff_px
			if state == State.IDLE:
				# Keyboard focus reads like a focused button: the even, round glow.
				_slot_a.even = move_toward(_slot_a.even, 1.0, even_rate)
		elif state == State.IDLE:
			_slot_a.cursor = to_source(_pointer)
			# Deep inside a big object (the furnace) the outline can be further than the
			# spotlight reaches: widen it by the depth so the nearest edge always lights.
			var inside := hit.signed_distance(_slot_a.id, _slot_a.cursor)
			var depth := maxf(inside, 0.0) * art_scale()
			_slot_a.falloff = cfg.falloff_px + depth
			# On the object: the light runs evenly all round it; near it: it leans toward the cursor.
			_slot_a.even = move_toward(_slot_a.even, 1.0 if inside > 0.0 else 0.0, even_rate)
	_caption_box.modulate.a = _slot_a.amount if state != State.TRANSITION else _slot_a.amount * (1.0 - _fade.modulate.a)
	_update_occluders()
	_push_uniforms(reduced)


func _push_uniforms(reduced: bool) -> void:
	var cfg := def.glow_config()
	var m := _glow_mat
	m.set_shader_parameter("amount_a", _slot_a.amount)
	m.set_shader_parameter("amount_b", _slot_b.amount)
	m.set_shader_parameter("cursor_a", _slot_a.cursor)
	m.set_shader_parameter("cursor_b", _slot_b.cursor)
	m.set_shader_parameter("falloff_a", _slot_a.falloff)
	m.set_shader_parameter("falloff_b", _slot_b.falloff)
	m.set_shader_parameter("flare_a", _slot_a.flare)
	m.set_shader_parameter("flare_b", _slot_b.flare)
	m.set_shader_parameter("even_a", _slot_a.even)
	m.set_shader_parameter("even_b", _slot_b.even)
	m.set_shader_parameter("pulse_a", 0.0 if reduced else _slot_a.pulse)
	m.set_shader_parameter("pulse_b", 0.0)
	m.set_shader_parameter("pulse_ring_px", cfg.pulse_ring_px)
	m.set_shader_parameter("pulse_ring_width_px", cfg.pulse_ring_width_px)
	m.set_shader_parameter("pulse_ring_strength", cfg.pulse_ring_strength)
	m.set_shader_parameter("source_size", Vector2(def.source_size))
	m.set_shader_parameter("sdf_range", def.sdf_range_px)
	m.set_shader_parameter("px_per_src", art_scale())
	m.set_shader_parameter("rim_px", cfg.rim_px)
	m.set_shader_parameter("glow_px", cfg.glow_px)
	m.set_shader_parameter("rim_softness_px", cfg.rim_softness_px)
	m.set_shader_parameter("soft_limit", cfg.soft_limit)
	m.set_shader_parameter("rim_strength", cfg.rim_strength)
	m.set_shader_parameter("glow_strength", cfg.glow_strength)
	m.set_shader_parameter("wash_strength", cfg.wash_strength)
	m.set_shader_parameter("flare_boost", cfg.flare_boost)
	m.set_shader_parameter("glow_colour", cfg.colour)
	m.set_shader_parameter("reduced", reduced)
	m.set_shader_parameter("reduced_rim_strength", cfg.reduced_rim_strength)
	m.set_shader_parameter("reduced_flare_boost", cfg.reduced_flare_boost)


func _set_target(id: StringName) -> void:
	if id == target:
		return
	if id == &"":
		keyboard_focus = false
	# The old one fades out from where it was; the new one fades in.
	if _slot_a.id != &"" and _slot_a.id != id:
		_slot_b = _slot_a.duplicate()
	if _slot_b.id == id and id != &"":
		var amount: float = _slot_b.amount
		_slot_a = _slot_b.duplicate()
		_slot_a.amount = amount
		_slot_b.amount = 0.0
		_slot_b.id = &""
	elif id != &"":
		_slot_a = _empty_slot(id)
		_slot_a.cursor = to_source(_pointer)
		_slot_a.falloff = def.glow_config().falloff_px
		# Arriving on the object directly (or by keyboard) starts round, not leaning.
		if keyboard_focus or (hit != null and hit.signed_distance(id, _slot_a.cursor) > 0.0):
			_slot_a.even = 1.0
	else:
		var keep := _empty_slot(&"")
		keep.cursor = _slot_a.cursor
		keep.falloff = _slot_a.falloff
		_slot_a = keep
	target = id
	_bind_slot_textures()
	refresh_caption()
	target_changed.emit(id)


## Re-reads the lit object's caption (after caption_overrides changed).
func refresh_caption() -> void:
	var h := def.hotspot(target) if def != null and target != &"" else null
	if h == null:
		return
	var o: Array = caption_overrides.get(target, [h.label, h.hint])
	_caption.text = o[0]
	_caption_hint.text = o[1]
	_caption_hint.visible = not String(o[1]).is_empty()


## The caption shown now: [label, hint] (tests).
func caption_text() -> Array:
	return [_caption.text, _caption_hint.text]


static func _empty_slot(id: StringName) -> Dictionary:
	return {"id": id, "amount": 0.0, "cursor": Vector2(-10000, -10000), "falloff": 140.0, "flare": 0.0, "even": 0.0, "pulse": 0.0}


func _bind_slot_textures() -> void:
	_glow_mat.set_shader_parameter("sdf_a", _sdf_tex.get(_slot_a.id))
	_glow_mat.set_shader_parameter("sdf_b", _sdf_tex.get(_slot_b.id))


func _layout() -> void:
	if def == null:
		return
	var r := art_rect()
	for c: Control in [_lights, _glow, _occluder, _emission]:
		c.position = r.position
		c.size = r.size
		c.queue_redraw()
	_caption_box.position = Vector2(0, caption_top if caption_top >= 0.0 else size.y * 0.035)
	_caption_box.size = Vector2(size.x, 0)
	queue_redraw()


func _draw() -> void:
	if def == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), def.letterbox_colour)
	if _layer_set != null:
		var r := art_rect()
		_draw_layers(self, r.position, art_scale(), 0, false)
	elif _art != null:
		draw_texture_rect(_art, art_rect(), false)


## True when this variant is painted in layers (InteriorLayerSet).
func is_layered() -> bool:
	return _layer_set != null


## Index of the first layer the occluders redraw over the glow (-1: none). Tests and captures.
func occluding_from() -> int:
	return _occlude_from


## Paints the layers from `first` on: the additive ones when `additive`, else the painted ones.
func _draw_layers(ci: CanvasItem, origin: Vector2, k: float, first: int, additive: bool) -> void:
	var src := Vector2(def.source_size)
	for i in range(maxi(first, 0), _layer_set.layers.size()):
		var l := _layer_set.layers[i]
		if l.additive != additive or i >= _layer_tex.size() or _layer_tex[i] == null:
			continue
		var r := l.draw_rect_for(src)
		ci.draw_texture_rect(_layer_tex[i], Rect2(origin + r.position * k, r.size * k), false)


func _draw_occluders() -> void:
	if _layer_set == null or _occlude_from < 0:
		return
	_draw_layers(_occluder, Vector2.ZERO, art_scale(), _occlude_from, false)


func _draw_emission() -> void:
	if _layer_set == null:
		return
	_draw_layers(_emission, Vector2.ZERO, art_scale(), 0, true)


## Which layer the occluders start from: the one after the lit (or fading) object's own layer.
func _update_occluders() -> void:
	var want := -1
	if _layer_set != null:
		var id: StringName = _slot_a.id if _slot_a.id != &"" else (_slot_b.id if _slot_b.amount > 0.0 else &"")
		var idx := _layer_set.index_of_hotspot(id)
		var hs := def.hotspot(id) if def != null else null
		if idx >= 0 and not (hs != null and hs.glow_through):
			want = idx + 1
	if want != _occlude_from:
		_occlude_from = want
		_occluder.queue_redraw()


# --- Input ---------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if def == null:
		return
	if event is InputEventMouseMotion:
		_pointer = event.position
		if keyboard_focus and event.relative.length() < 0.5:
			return
		keyboard_focus = false
		if state == State.IDLE and not input_locked:
			_set_target(pick_at(_pointer))
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		_pointer = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if state == State.IDLE and not input_locked:
				keyboard_focus = false
				var id := pick_at(_pointer)
				if id != &"":
					activate(id)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel_activation()
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if def == null or not is_visible_in_tree() or input_locked:
		return
	if event is InputEventMouse:
		return
	if event.is_action_pressed(&"ui_cancel"):
		if not cancel_activation():
			back_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if state != State.IDLE:
		if event.is_pressed():
			get_viewport().set_input_as_handled()
		return
	var next := &""
	var handled := true
	# Tab opens the pack everywhere in the game (toggle_inventory); leave it to the HUD.
	if InputMap.has_action(&"toggle_inventory") and event.is_action(&"toggle_inventory"):
		return
	if event.is_action_pressed(&"ui_focus_next"):
		next = InteriorHitMap.cycle(focus_order(), target, 1, eligible)
	elif event.is_action_pressed(&"ui_focus_prev"):
		next = InteriorHitMap.cycle(focus_order(), target, -1, eligible)
	elif event.is_action_pressed(&"ui_right"):
		next = neighbour(target, Vector2.RIGHT)
	elif event.is_action_pressed(&"ui_left"):
		next = neighbour(target, Vector2.LEFT)
	elif event.is_action_pressed(&"ui_up"):
		next = neighbour(target, Vector2.UP)
	elif event.is_action_pressed(&"ui_down"):
		next = neighbour(target, Vector2.DOWN)
	elif event.is_action_pressed(&"ui_accept") or (InputMap.has_action(&"interact") and event.is_action_pressed(&"interact")):
		if target != &"":
			activate(target)
		else:
			next = InteriorHitMap.cycle(focus_order(), target, 1, eligible)
	else:
		handled = false
	if next != &"":
		focus_object(next)
	if handled:
		get_viewport().set_input_as_handled()
