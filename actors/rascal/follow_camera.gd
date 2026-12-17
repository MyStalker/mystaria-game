class_name FollowCamera
extends Camera2D
## Fixed-orientation camera that follows a target with light smoothing and adjustable zoom
## (mouse wheel or +/-). Never rotates. Concealment of unseen terrain is the visibility system's
## job, not the camera's.
##
## Close-up (Stalker, 2026-12-17): past the last of `zoom_levels` the wheel keeps zooming in, in
## even steps of about `close_step`, until Rascal's body fills `fill_fraction` of the screen height
## (measured from the sprite he is drawn with, so it holds with the D-scale art and spacing and at
## any window size). As it closes in, the view centres on his middle instead of his feet.
##
## Look around (Stalker, 2026-12-17): hold Ctrl (action `camera_look`) to move the view away from
## Rascal. While held, the move keys (WASD) pan the view instead of moving him, and resting the
## mouse near a screen edge pans toward that edge. The view goes at most `look_range_screens`
## screens from him and never past the map edge. Releasing Ctrl eases the view back onto him in
## `look_return_time` seconds. Works out of combat and in combat; not while a station, shop or
## dialogue has taken Rascal's controls.

@export var zoom_levels: PackedFloat32Array = [1.0, 1.25, 1.5, 2.0, 2.5, 3.0]
@export var start_zoom_index := 3
@export var follow_speed := 12.0
@export var zoom_speed := 10.0
## Close-up steps past the last zoom level grow by about this much each.
@export var close_step := 1.5
## How much of the screen height Rascal's body fills at the closest zoom.
@export var fill_fraction := 1.0

@export_group("Look around")
## Pan speed of the move keys and of the screen edges, in screen pixels per second.
@export var look_key_speed := 1400.0
@export var look_edge_speed := 1400.0
## Edge band that pans, as a share of the screen's shorter side.
@export var look_edge_margin := 0.06
## Furthest the view may go from Rascal, in screens (each axis), at the default zoom or wider.
@export var look_range_screens := 1.5
## Seconds the view takes to ease back onto Rascal after Ctrl is released.
@export var look_return_time := 0.2

var target: Node2D
var _zoom_index := 0
## The zoom levels are as seen at the old 1280x720 base. The base is now 1920x1080, so the camera
## zooms in by the ratio of the two and the world keeps its on-screen size and framing (same tiles
## across the screen as before). 1.5 at 1080p.
var view_scale := 1.0
## Extra zoom on top of the level, 1 normally (the D-scale demo's cell spacing sets 4/3).
var zoom_factor := 1.0

## Where the view is, relative to Rascal (world pixels). Zero unless looking around.
var look_offset := Vector2.ZERO
## True while Ctrl is held and looking around is allowed.
var looking := false
## World bounds the view may not leave while looking around (the map); empty = no bound.
var map_rect := Rect2()
## Tests: stands in for the mouse position (viewport pixels); null = the real mouse.
var mouse_override: Variant = null
var _return_from := Vector2.ZERO
var _return_t := 1.0


func _ready() -> void:
	ignore_rotation = true
	add_to_group(&"follow_camera")
	view_scale = float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)) / 720.0
	_zoom_index = clampi(start_zoom_index, 0, zoom_levels.size() - 1)
	zoom = Vector2.ONE * current_zoom_level()
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func snap_to_target() -> void:
	if target != null:
		look_offset = Vector2.ZERO
		looking = false
		_return_t = 1.0
		global_position = focus_point()
		reset_smoothing()


func _physics_process(delta: float) -> void:
	var z := current_zoom_level()
	zoom = zoom.lerp(Vector2(z, z), clampf(delta * zoom_speed, 0.0, 1.0))
	if target == null:
		return
	var easing_back := _update_look(delta)
	var goal := focus_point() + look_offset
	if looking or easing_back:
		# The look offset itself moves smoothly (keys, edges, the ease back): follow it exactly.
		global_position = goal
	else:
		global_position = global_position.lerp(goal, clampf(delta * follow_speed, 0.0, 1.0))


# --- Zoom ----------------------------------------------------------------------------------------

## Every zoom level, closest last: `zoom_levels` and then the close-up steps up to the level where
## Rascal fills the screen (none without a target to measure).
func levels() -> PackedFloat32Array:
	var out := zoom_levels.duplicate()
	var last := zoom_levels[zoom_levels.size() - 1]
	var fill := fill_level()
	if fill > last * 1.01:
		var n := maxi(1, ceili(log(fill / last) / log(maxf(close_step, 1.01))))
		var ratio := pow(fill / last, 1.0 / n)
		for i in range(1, n + 1):
			out.append(last * pow(ratio, i) if i < n else fill)
	return out


## The level (before view_scale and zoom_factor) at which the target's body is `fill_fraction` of
## the screen height, or 0 when there is nothing to measure.
func fill_level() -> float:
	var body := target_body_height()
	if body <= 0.0:
		return 0.0
	return _viewport_height() * fill_fraction / (body * view_scale * zoom_factor)


## Height of the target's drawn body in world pixels (0 if it does not say).
func target_body_height() -> float:
	if target != null and target.has_method(&"body_height"):
		return float(target.call(&"body_height"))
	return 0.0


## The camera zoom the current level asks for (the level times view_scale and zoom_factor).
func current_zoom_level() -> float:
	var lv := levels()
	return lv[clampi(_zoom_index, 0, lv.size() - 1)] * view_scale * zoom_factor


## The zoom of the default level (start_zoom_index), with view_scale and zoom_factor.
func default_zoom_level() -> float:
	return zoom_levels[clampi(start_zoom_index, 0, zoom_levels.size() - 1)] * view_scale * zoom_factor


func step_zoom(steps: int) -> void:
	_zoom_index = clampi(_zoom_index + steps, 0, levels().size() - 1)


## Zooms all the way in (Rascal fills the screen).
func zoom_to_closest() -> void:
	_zoom_index = levels().size() - 1


## What the camera centres on before any look offset: Rascal's feet, rising to the middle of his
## body as the view closes in past the last ordinary zoom level.
func focus_point() -> Vector2:
	if target == null:
		return global_position
	var p := target.global_position
	var fill := fill_level()
	var last := zoom_levels[zoom_levels.size() - 1]
	if fill > last:
		var lv := zoom.x / (view_scale * zoom_factor)
		var t := clampf((lv - last) / (fill - last), 0.0, 1.0)
		p.y -= target_body_height() * 0.5 * t
	return p


func _viewport_height() -> float:
	if is_inside_tree():
		return get_viewport_rect().size.y
	return float(ProjectSettings.get_setting("display/window/size/viewport_height", 720))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		step_zoom(1)
	elif event.is_action_pressed(&"zoom_out"):
		step_zoom(-1)


# --- Look around ---------------------------------------------------------------------------------

## Whether holding Ctrl may move the view now: Rascal has his controls, or a fight is on (turns
## take his free movement away, but looking over the field is what the view is for).
func look_allowed() -> bool:
	if target == null or not is_inside_tree():
		return false
	if &"input_enabled" in target and not bool(target.get(&"input_enabled")):
		var combat := get_tree().get_first_node_in_group(&"combat")
		return combat != null and bool(combat.get(&"in_combat"))
	return true


## True while the move keys pan the view instead of moving Rascal (read live, so whoever asks
## first in a frame, Rascal or the camera, gets the same answer).
func is_looking() -> bool:
	return look_allowed() and Input.is_action_pressed(&"camera_look")


## Updates `look_offset` for this frame. Returns true while the view eases back onto Rascal.
func _update_look(delta: float) -> bool:
	if is_looking():
		looking = true
		_return_t = 1.0
		var vel := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") * look_key_speed
		vel += edge_pan_direction() * look_edge_speed
		look_offset = clamp_look(look_offset + vel / maxf(zoom.x, 0.001) * delta)
		return false
	if looking:
		looking = false
		_return_from = look_offset
		_return_t = 0.0
	if _return_t < 1.0:
		_return_t = minf(1.0, _return_t + delta / maxf(look_return_time, 0.001))
		var k := 1.0 - pow(1.0 - _return_t, 3.0)  # ease out
		look_offset = _return_from * (1.0 - k)
		if _return_t >= 1.0:
			look_offset = Vector2.ZERO
		return true
	return false


## -1..1 on each axis: how far into an edge band of the screen the mouse rests (0 when it is in
## the middle or outside the window).
func edge_pan_direction() -> Vector2:
	var vp := get_viewport_rect().size
	var pos: Vector2 = mouse_override if mouse_override != null else get_viewport().get_mouse_position()
	if pos.x < 0.0 or pos.y < 0.0 or pos.x > vp.x or pos.y > vp.y:
		return Vector2.ZERO
	var m := maxf(look_edge_margin * minf(vp.x, vp.y), 1.0)
	var d := Vector2.ZERO
	if pos.x < m:
		d.x = -(m - pos.x) / m
	elif pos.x > vp.x - m:
		d.x = (pos.x - (vp.x - m)) / m
	if pos.y < m:
		d.y = -(m - pos.y) / m
	elif pos.y > vp.y - m:
		d.y = (pos.y - (vp.y - m)) / m
	return d.clamp(-Vector2.ONE, Vector2.ONE)


## The look offset kept within `look_range_screens` (screens at the default zoom, or at the current
## one when wider) and the map.
func clamp_look(off: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	var z := minf(maxf(zoom.x, 0.001), default_zoom_level())
	var limit := vp / z * look_range_screens
	off = off.clamp(-limit, limit)
	if map_rect.has_area() and target != null:
		var f := focus_point()
		off = (f + off).clamp(map_rect.position, map_rect.end) - f
	return off
