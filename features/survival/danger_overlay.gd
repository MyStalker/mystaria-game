extends Node2D
## F6 debug overlay: for each danger source, a solid ring at its view range and a dashed ring at
## the sprint-danger radius (view range x multiplier). Red tint while Rascal is inside.

var feature: SurvivalFeature


func _process(_delta: float) -> void:
	visible = DebugFlags.is_on(&"danger_range")
	if visible:
		queue_redraw()


func _draw() -> void:
	if feature == null:
		return
	var tile := float(Grid.TILE_SIZE)
	for src in DangerSource.all_active(get_tree()):
		var p := to_local(src.global_position)
		var view: float = src.get("view_range_tiles") * tile
		var danger: float = view * feature.config.danger_range_multiplier
		var hot := feature.in_danger and src.global_position.distance_to(feature.rascal_position()) <= danger
		var c := Color(1.0, 0.3, 0.25, 0.9) if hot else Color(1.0, 0.75, 0.3, 0.8)
		draw_circle(p, danger, Color(c, 0.07))
		draw_arc(p, view, 0.0, TAU, 64, c, 2.0)
		_dashed_circle(p, danger, c)


func _dashed_circle(center: Vector2, radius: float, color: Color) -> void:
	var segments := 48
	for i in segments:
		if i % 2 == 0:
			var a0 := TAU * i / segments
			var a1 := TAU * (i + 1) / segments
			draw_arc(center, radius, a0, a1, 4, color, 1.5)
