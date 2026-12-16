class_name FollowCamera
extends Camera2D
## Fixed-orientation camera that follows a target with light smoothing and adjustable zoom
## (mouse wheel or +/-). Never rotates. Concealment of unseen terrain is the visibility system's
## job, not the camera's.

@export var zoom_levels: PackedFloat32Array = [1.0, 1.25, 1.5, 2.0, 2.5, 3.0]
@export var start_zoom_index := 3
@export var follow_speed := 12.0
@export var zoom_speed := 10.0

var target: Node2D
var _zoom_index := 0
## The zoom levels are as seen at the old 1280x720 base. The base is now 1920x1080, so the camera
## zooms in by the ratio of the two and the world keeps its on-screen size and framing (same tiles
## across the screen as before). 1.5 at 1080p.
var view_scale := 1.0
## Extra zoom on top of the level, 1 normally (the D-scale demo's cell spacing sets 4/3).
var zoom_factor := 1.0


func _ready() -> void:
	ignore_rotation = true
	view_scale = float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)) / 720.0
	_zoom_index = clampi(start_zoom_index, 0, zoom_levels.size() - 1)
	zoom = Vector2.ONE * current_zoom_level()
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func snap_to_target() -> void:
	if target != null:
		global_position = target.global_position
		reset_smoothing()


func _physics_process(delta: float) -> void:
	if target != null:
		global_position = global_position.lerp(target.global_position, clampf(delta * follow_speed, 0.0, 1.0))
	var z := current_zoom_level()
	zoom = zoom.lerp(Vector2(z, z), clampf(delta * zoom_speed, 0.0, 1.0))


## The camera zoom the current level asks for (the level times view_scale and zoom_factor).
func current_zoom_level() -> float:
	return zoom_levels[_zoom_index] * view_scale * zoom_factor


func step_zoom(steps: int) -> void:
	_zoom_index = clampi(_zoom_index + steps, 0, zoom_levels.size() - 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		step_zoom(1)
	elif event.is_action_pressed(&"zoom_out"):
		step_zoom(-1)
