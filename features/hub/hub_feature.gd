class_name HubFeature
extends Node
## The prototype's test hub (Assignment 001 section 15) and the ways back to it.
##
## In the hub (map kind &"hub", built by HubMap) it places one labelled station per entry in the
## map's `stations` metadata. Stand at a station and press E:
##   cave entrance   start a new underground expedition
##   pantry and well health, mana, food, water and sprint reserve back to full, and the
##                   placeholder trail bread / healing draughts topped up (hotbar item tests)
##   anvil           repair every tool
##   timber pile     take wooden supports (HubConfig.supports_per_visit)
##   test board      open the test and debug panel (also F10)
##   ore bin         empty the ore you carry into a running tally
##   practice room   the old hand-made room with every rock type
## The bed (sleep) and the signpost (surface mining) are the survival and surface features' own;
## the hub only names them.
##
## Elsewhere it only provides the way back: a ladder at a cave's entrance (optional, HubConfig)
## and a door in the practice room.
##
## Tunables: res://data/config/hub.tres (docs/TUNING.md).

const DEFAULT_CONFIG := preload("res://data/config/hub.tres")

@export var config: HubConfig = DEFAULT_CONFIG

var context: WorldContext
var stations: Array[HubStation] = []

var _prompt: Label
var _near: HubStation


func setup(p_context: WorldContext) -> void:
	context = p_context
	name = "Hub"
	var placed: Array = []
	match context.kind:
		&"hub":
			placed = context.terrain.metadata.get("stations", [])
			context.camera.step_zoom(config.zoom_steps_on_arrival)
			context.hud.show_hint("Test hub: walk up to a station and press E", 6.0)
		&"underground":
			var entrance: Variant = context.terrain.metadata.get("entrance_cell")
			if config.ladder_at_cave_entrance and entrance != null:
				# Just inside the entrance, a couple of tiles from where Rascal arrives.
				var cell: Vector2i = entrance
				if not context.terrain.is_solid(cell + Vector2i.DOWN):
					cell += Vector2i.DOWN
				placed = [{ "id": &"way_out", "cell": cell }]
		&"sandbox":
			var door: Variant = context.terrain.metadata.get("hub_door_cell")
			if door != null:
				placed = [{ "id": &"hub_door", "cell": door }]
	if placed.is_empty():
		queue_free()
		return
	var props: Node2D = context.world.get_node_or_null(^"Props") if context.world else null
	if props == null:
		props = context.overlay_root
	for entry: Dictionary in placed:
		var s := HubStation.new(entry.id)
		s.position = Grid.cell_to_world(entry.cell)
		props.add_child(s)
		stations.append(s)
	_prompt = Label.new()
	_prompt.visible = false
	context.hud.add_prompt(_prompt)
	_refresh_notes()


func station(id: StringName) -> HubStation:
	for s in stations:
		if s.id == id:
			return s
	return null


## The usable station Rascal is standing at, or null.
func station_in_range() -> HubStation:
	var best: HubStation = null
	var best_d := config.use_range_tiles * Grid.TILE_SIZE
	for s in stations:
		if not s.usable():
			continue
		var d := context.rascal.global_position.distance_to(s.global_position)
		if d <= best_d:
			best_d = d
			best = s
	return best


func _process(_delta: float) -> void:
	if _prompt == null:
		return
	var near := station_in_range()
	if near != _near:
		if _near != null:
			_near.highlighted = false
		_near = near
		if near != null:
			near.highlighted = true
			_prompt.text = _prompt_for(near)
	_prompt.visible = near != null


func _prompt_for(s: HubStation) -> String:
	if s.id == &"supports":
		return "E: Take %d wooden supports" % config.supports_per_visit
	return s.prompt


func _unhandled_input(event: InputEvent) -> void:
	if _prompt == null or not event.is_action_pressed(&"interact"):
		return
	var near := station_in_range()
	if near != null:
		get_viewport().set_input_as_handled()
		use(near.id)


## Does what the station `id` does. Returns false for an unknown or name-only station.
func use(id: StringName) -> bool:
	match id:
		&"cave":
			Events.underground_expedition_requested.emit()
		&"restore":
			var msg := HubActions.restore_all(get_tree())
			var food := HubActions.give_provisions(context)
			context.hud.show_hint(msg if food == "" else "%s. %s" % [msg, food], 3.0)
		&"repair":
			context.hud.show_hint(HubActions.repair_tools(context), 2.5)
		&"supports":
			context.hud.show_hint(HubActions.give_supports(context, config.supports_per_visit), 2.5)
		&"debug":
			Events.debug_panel_requested.emit()
		&"stash":
			context.hud.show_hint(HubActions.stash_materials(context), 4.0)
			_refresh_notes()
		&"practice":
			Events.practice_room_requested.emit()
		&"way_out", &"hub_door":
			Events.expedition_exit_requested.emit()
		_:
			return false
	return true


func _refresh_notes() -> void:
	var bin := station(&"stash")
	if bin != null:
		bin.note = "holds %d" % HubActions.stockpile_total() if HubActions.stockpile_total() > 0 else "empty"


func _exit_tree() -> void:
	for s in stations:
		if is_instance_valid(s):
			s.queue_free()
