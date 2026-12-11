extends Node2D
## F4 debug overlay (DebugFlags "stability"): every dug tile tinted green (stable), amber
## (unstable) or red (critical) with its distance in steps from the nearest anchor; supports marked
## "S"; natural passages faintly outlined; pending cave-ins show their remaining seconds.
## Debug only: draws above the fog and ignores line of sight.

const Z := 11
const COLORS := {
	StabilityMap.Level.STABLE: Color(0.2, 0.9, 0.3, 0.28),
	StabilityMap.Level.UNSTABLE: Color(1.0, 0.7, 0.1, 0.38),
	StabilityMap.Level.CRITICAL: Color(1.0, 0.15, 0.1, 0.45),
}
## Natural passage outlines are drawn within this many tiles of the camera centre only.
const NATURAL_RADIUS := 24

var system: CaveInSystem
var camera: Camera2D


func _init() -> void:
	z_index = Z
	z_as_relative = false


func _ready() -> void:
	visible = DebugFlags.is_on(&"stability")
	DebugFlags.changed.connect(_on_flag)


func _on_flag(flag: StringName, enabled: bool) -> void:
	if flag == &"stability":
		visible = enabled
		queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if system == null:
		return
	var font := ThemeDB.fallback_font
	var st := system.stability
	if camera != null:
		var cc := Grid.world_to_cell(camera.get_screen_center_position())
		for y in range(cc.y - NATURAL_RADIUS, cc.y + NATURAL_RADIUS + 1):
			for x in range(cc.x - NATURAL_RADIUS, cc.x + NATURAL_RADIUS + 1):
				var c := Vector2i(x, y)
				if st.is_natural(c):
					draw_rect(Grid.cell_rect(c).grow(-2), Color(0.3, 0.8, 1.0, 0.18), false, 1.0)
	for c: Vector2i in st.dug_cells():
		var l := st.level(c)
		var r := Grid.cell_rect(c)
		draw_rect(r, COLORS[l])
		var d := st.distance(c)
		var text := "S" if system.has_support(c) else ("∞" if d >= StabilityMap.UNREACHABLE else str(d))
		draw_string(font, r.position + Vector2(3, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	for c: Vector2i in system.support_cells():
		if not st.is_dug(c):
			draw_string(font, Grid.cell_rect(c).position + Vector2(3, 13), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	for z in system.zones:
		for c in z.cells:
			draw_rect(Grid.cell_rect(c).grow(-1), Color(1, 0.1, 0.1, 0.9), false, 2.0)
		if not z.cells.is_empty():
			var p := Grid.cell_rect(z.cells[0]).position + Vector2(3, 28)
			draw_string(font, p, "%.1fs" % maxf(z.time_left, 0.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 0.85, 0.8))
