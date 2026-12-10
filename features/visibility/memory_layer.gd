class_name MemoryLayer
extends TileMapLayer
## Draws Rascal's remembered snapshot of terrain over the live tiles, for cells that are out of
## sight. Visible and never-seen cells are left empty (live tiles show through; the fog then
## covers unseen ones). Reuses TerrainView's tile art, with collision off: memory is never solid.
## Added as a child of TerrainView so it draws above the tiles but below props.

var vis: VisibilityMap


func setup(p_vis: VisibilityMap, tile_set_source: TileSet) -> void:
	vis = p_vis
	name = "VisibilityMemory"
	tile_set = tile_set_source
	collision_enabled = false
	navigation_enabled = false
	vis.changed.connect(_on_changed)


func _on_changed(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if vis.get_state(cell) == VisibilityMap.REMEMBERED:
			set_cell(cell, TerrainView.SOURCE_ID, Vector2i(vis.remembered_terrain_index(cell), 0))
		else:
			erase_cell(cell)
