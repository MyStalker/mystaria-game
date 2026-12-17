class_name Rascal
extends CharacterBody2D
## Rascal, the player kobold. Continuous (non-grid) movement with normalized diagonals,
## collision against solid terrain, Shift sprint, mouse aim and four-way facing (FacingDir).
##
## Extension points:
## - `sprint_permitted`: set false by the survival system to block sprinting (no reserve left).
## - `speed_multiplier`: future magical movement, encumbrance, terrain effects.
## - `move_intent_override`: drive movement from code (tests, cutscenes, combat grid alignment).
## - `$Visual` draws the four-way sprite char_rascal_<facing>; replace it with an animated sprite
##   scene exposing the same `facing`, `facing_left` and `moving` properties. Equipment layers
##   belong inside it.

enum MoveState { IDLE, WALK, SPRINT }

signal move_state_changed(state: MoveState)

@export var config: MovementConfig = preload("res://data/config/rascal_movement.tres")

var sprint_permitted := true
var speed_multiplier := 1.0
## Set by InventoryFeature while Rascal carries too much to sprint (separate from survival's
## sprint_permitted so the two systems never overwrite each other).
var sprint_blocked_by_load := false
## When not null, a Vector2 used instead of WASD input. `sprint_override` likewise for Shift.
var move_intent_override: Variant = null
var sprint_override: Variant = null
## When false, player input is ignored (menus, cutscenes). Overrides still work.
var input_enabled := true
## When true (e.g. during a sword swing and its recovery), Rascal does not move, even with an override.
var movement_locked := false

var move_state: MoveState = MoveState.IDLE
## FacingDir.DOWN / UP / LEFT / RIGHT.
var facing: int = FacingDir.DOWN
## Last horizontal side he leaned toward, kept while facing up or down (which hand the pickaxe
## sits in).
var facing_left := false

## Mouse aim, refreshed every frame.
var aim_world_position := Vector2.ZERO
var aim_cell := Vector2i.ZERO
var aim_direction := Vector2.DOWN

var _stride_accum := 0.0

@onready var visual: Node2D = $Visual
@onready var collision: CollisionShape2D = $Collision


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"casts_shadow")
	var circle := CircleShape2D.new()
	circle.radius = config.collision_radius
	collision.shape = circle
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Collide with terrain (layer 1) and world obstacles (layer 2).
	collision_mask = 0b11
	collision_layer = 0b100  # layer 3: player


func _physics_process(delta: float) -> void:
	_update_aim()
	var intent := get_move_intent()
	var wants_sprint := get_sprint_intent() and sprint_permitted and not sprint_blocked_by_load and intent != Vector2.ZERO
	var tile := float(Grid.TILE_SIZE)
	var speed := config.walk_speed_tiles * tile * speed_multiplier
	if wants_sprint:
		speed *= config.sprint_multiplier
	var target := intent * speed
	var rate := (config.acceleration_tiles if intent != Vector2.ZERO else config.deceleration_tiles) * tile
	velocity = velocity.move_toward(target, rate * delta)

	var before := global_position
	move_and_slide()
	var moved := global_position.distance_to(before)

	var new_state := MoveState.IDLE
	if moved > 0.01 and intent != Vector2.ZERO:
		new_state = MoveState.SPRINT if wants_sprint else MoveState.WALK
	_set_move_state(new_state)
	_update_facing(intent)

	if moved > 0.0:
		Events.player_moved.emit(moved, move_state == MoveState.SPRINT)
		_stride_accum += moved
		var stride := config.stride_tiles * tile
		if _stride_accum >= stride:
			_stride_accum = fmod(_stride_accum, stride)
			Events.footstep.emit(global_position, move_state == MoveState.SPRINT)
	if visual != null:
		visual.set("facing", facing)
		visual.set("facing_left", facing_left)
		visual.set("moving", move_state != MoveState.IDLE)
		visual.set("sprinting", move_state == MoveState.SPRINT)


## Normalized movement direction from WASD (or the override). Diagonals have length 1.
func get_move_intent() -> Vector2:
	if movement_locked:
		return Vector2.ZERO
	if move_intent_override != null:
		return (move_intent_override as Vector2).limit_length(1.0)
	if not input_enabled:
		return Vector2.ZERO
	if _camera_is_looking():
		# Holding Ctrl to look around: the move keys pan the view and he stands still.
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").limit_length(1.0)


func _camera_is_looking() -> bool:
	var cam := get_tree().get_first_node_in_group(&"follow_camera") if is_inside_tree() else null
	return cam != null and cam.is_looking()


func get_sprint_intent() -> bool:
	if sprint_override != null:
		return sprint_override
	return input_enabled and Input.is_action_pressed(&"sprint")


## Turns to face a world position (e.g. while mining). Movement input overrides it next frame.
## `dead_zone` (pixels): a target this close to his feet leaves the facing alone (no flicker).
func face_toward(world_pos: Vector2, dead_zone: float = 1.0) -> void:
	var d := world_pos - global_position
	if d.length() <= dead_zone:
		return
	facing = FacingDir.from_vector(d, facing)
	if absf(d.x) > dead_zone:
		facing_left = d.x < 0.0


## Distance in tiles from Rascal to the centre of a cell.
func distance_to_cell_tiles(cell: Vector2i) -> float:
	return global_position.distance_to(Grid.cell_to_world(cell)) / Grid.TILE_SIZE


func _update_aim() -> void:
	aim_world_position = get_global_mouse_position()
	aim_cell = Grid.world_to_cell(aim_world_position)
	var d := aim_world_position - global_position
	if d.length_squared() > 0.0001:
		aim_direction = d.normalized()


## Moving: face the movement direction. Standing still: face the mouse (Stalker, 2026-12-10).
func _update_facing(intent: Vector2) -> void:
	if intent == Vector2.ZERO:
		if input_enabled and move_intent_override == null:
			face_toward(aim_world_position, 4.0)
		return
	facing = FacingDir.from_vector(intent, facing)
	if absf(intent.x) > 0.2:
		facing_left = intent.x < 0.0


func _set_move_state(s: MoveState) -> void:
	if s != move_state:
		move_state = s
		move_state_changed.emit(s)


## Height of his drawn body in world pixels (the camera's closest zoom fills the screen with it).
func body_height() -> float:
	return CharacterSprites.body_height(&"rascal")


## Cast-shadow source for the lighting feature (ActorShadowLayer).
func shadow_caster_info() -> Dictionary:
	return CharacterSprites.shadow_caster_info(&"rascal", visual.facing, global_position)
