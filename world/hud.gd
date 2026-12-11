class_name Hud
extends CanvasLayer
## Minimal HUD host. Features add their own widgets with add_panel(); the integration pass will
## arrange them properly. Also hosts the F1 debug info panel.

var _panels: VBoxContainer
## Top-right column: corner widgets (minimap) stacked above the F1 debug label.
var _corner: VBoxContainer
var _debug_label: Label
## Overworld tool widgets (pickaxe, prospector, supports): hidden as a group in tactical combat.
var _tool_panels: VBoxContainer
var context: WorldContext


func _ready() -> void:
	layer = 10
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_panels = VBoxContainer.new()
	_panels.add_theme_constant_override("separation", 6)
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_panels)
	_tool_panels = VBoxContainer.new()
	_tool_panels.add_theme_constant_override("separation", 6)
	_tool_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.add_child(_tool_panels)

	_corner = VBoxContainer.new()
	_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.position += Vector2(-12, 12)
	_corner.alignment = BoxContainer.ALIGNMENT_BEGIN
	_corner.add_theme_constant_override("separation", 6)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_corner)

	_debug_label = Label.new()
	_debug_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_debug_label.add_theme_constant_override("outline_size", 4)
	_debug_label.visible = DebugFlags.is_on(&"info_panel")
	_corner.add_child(_debug_label)
	DebugFlags.changed.connect(_on_debug_flag)


## Adds a widget to the HUD's panel column. Returns it for chaining.
func add_panel(control: Control) -> Control:
	_panels.add_child(control)
	return control


## Adds an overworld tool widget (hidden together during tactical combat).
func add_tool_panel(control: Control) -> Control:
	_tool_panels.add_child(control)
	return control


func set_tool_panels_hidden(hidden: bool) -> void:
	_tool_panels.visible = not hidden


func tool_panels_hidden() -> bool:
	return not _tool_panels.visible


## Adds a widget to the top-right corner (e.g. the minimap), above the debug label.
func add_corner_panel(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_SHRINK_END
	_corner.add_child(control)
	_corner.move_child(_debug_label, -1)
	return control


func _on_debug_flag(flag: StringName, enabled: bool) -> void:
	if flag == &"info_panel":
		_debug_label.visible = enabled


func _process(_delta: float) -> void:
	if not _debug_label.visible or context == null or context.rascal == null:
		return
	var r := context.rascal
	var lines := PackedStringArray()
	lines.append("FPS %d" % Engine.get_frames_per_second())
	lines.append("Map %s  seed %s" % [context.kind, str(context.terrain.metadata.get("seed", "-"))])
	lines.append("Pos (%.1f, %.1f)  cell %s" % [r.global_position.x, r.global_position.y, Grid.world_to_cell(r.global_position)])
	lines.append("Speed %.2f tiles/s  %s" % [r.velocity.length() / Grid.TILE_SIZE, Rascal.MoveState.keys()[r.move_state]])
	lines.append("Facing %s%s" % [Rascal.Facing.keys()[r.facing], " (left)" if r.facing_left else ""])
	lines.append("Aim cell %s  %s" % [r.aim_cell, context.terrain.get_terrain(r.aim_cell).id])
	var tool := context.tools.selected()
	lines.append("Tool %s  durability %d/%d" % [tool.def.id, tool.durability, tool.def.max_durability] if tool else "Tool -")
	lines.append("Zoom %.2f" % context.camera.current_zoom_level())
	lines.append("F1 info  F2 grid  F3 sight  F4 stability  F5 ore  F6 danger")
	_debug_label.text = "\n".join(lines)
