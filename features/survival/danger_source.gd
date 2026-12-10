class_name DangerSource
extends Node2D
## Anything that makes sprinting costly nearby. Joins group &"danger_sources". The survival
## feature treats Rascal as "in danger" within `view_range_tiles * danger_range_multiplier`.
##
## Future enemies don't need to extend this: any node in group &"danger_sources" with a
## `view_range_tiles` property (and optionally an `active` bool) counts. View range here is the
## enemy's detection range, kept separate from Rascal's own line of sight.
##
## This script doubles as the debug "test enemy" marker (drawn as a red watcher).

const GROUP := &"danger_sources"

@export var view_range_tiles: float = 3.0
@export var active: bool = true
@export var draw_marker: bool = true


func _ready() -> void:
	add_to_group(GROUP)


func _draw() -> void:
	if not draw_marker:
		return
	var c := Color("c8423b") if active else Color("6d5a58")
	draw_circle(Vector2(0, 4), 10.0, Color(0, 0, 0, 0.3))
	var body := PackedVector2Array([Vector2(0, -13), Vector2(10, 0), Vector2(0, 11), Vector2(-10, 0)])
	draw_colored_polygon(body, c)
	draw_polyline(body + PackedVector2Array([body[0]]), c.darkened(0.45), 1.5)
	draw_circle(Vector2(0, -1), 4.0, Color("f3ede6"))
	draw_circle(Vector2(0, -1), 2.0, Color("1e1a22"))


## Danger sources currently in the tree that are active and have a view range.
static func all_active(tree: SceneTree) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for n in tree.get_nodes_in_group(GROUP):
		if n is Node2D and n.is_inside_tree() and n.get("view_range_tiles") != null and n.get("active") != false:
			out.append(n)
	return out
