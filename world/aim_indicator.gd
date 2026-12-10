extends Node2D
## Outlines the cell under the mouse (tile targeting). Features may set `color` (e.g. red when out
## of reach) each frame; it resets to the default when nothing claims it.

const DEFAULT_COLOR := Color(1, 1, 1, 0.55)

var rascal: Rascal
var color := DEFAULT_COLOR


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if rascal == null:
		return
	var r := Grid.cell_rect(rascal.aim_cell).grow(-1)
	draw_rect(r, color, false, 2.0)
	color = DEFAULT_COLOR
