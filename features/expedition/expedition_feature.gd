extends Node
## Expedition flow inside a procedural cave: places the exit door at the end of the main path
## (map metadata `exit_cell`). Standing at the door and pressing interact (E) leaves the cave:
## Events.expedition_exit_requested is emitted and the scene that owns maps (scenes/main.gd)
## discards the cave and returns to the start area. Entering a new cave is F9 for now.

## How close Rascal must be to use the door, in tiles.
const USE_RANGE_TILES := 1.3

var context: WorldContext
var door: ExitDoor
var _prompt: Label


func setup(p_context: WorldContext) -> void:
	context = p_context
	var exit_cell: Variant = context.terrain.metadata.get("exit_cell")
	if context.kind != &"underground" or exit_cell == null:
		queue_free()
		return
	door = ExitDoor.new()
	door.position = Grid.cell_to_world(exit_cell)
	context.world.get_node("Props").add_child(door)
	_prompt = Label.new()
	_prompt.text = "E: Leave the cave"
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	context.hud.add_panel(_prompt)


func door_in_range() -> bool:
	return door != null and context.rascal.global_position.distance_to(door.global_position) \
			<= USE_RANGE_TILES * Grid.TILE_SIZE


func _process(_delta: float) -> void:
	if door == null:
		return
	var near := door_in_range()
	door.highlighted = near
	_prompt.visible = near


func _unhandled_input(event: InputEvent) -> void:
	if door != null and event.is_action_pressed(&"interact") and door_in_range():
		get_viewport().set_input_as_handled()
		leave()


func leave() -> void:
	Events.expedition_exit_requested.emit()
