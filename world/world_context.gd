class_name WorldContext
extends RefCounted
## Everything a feature needs to plug into a running world. Passed to each feature's
## `setup(context)` by World. Add fields here only when two or more features need them.

var world: Node2D
var terrain: TerrainMap
var terrain_view: TerrainView
var rascal: Rascal
var camera: FollowCamera
## Node that feature overlays/props should be added under (draw order via z_index).
var overlay_root: Node2D
## CanvasLayer HUD; features add their panels with hud.add_panel(control).
var hud: Hud
## The player's carried inventory (minimal prototype inventory).
var inventory: Inventory
## Carried tools and the current selection (keys 1-3).
var tools: ToolBelt
## Weight hauled (pack + carried tools), capacity and encumbrance tier. InventoryFeature applies
## it to movement; the HUD's weight bars show it.
var carry_load: CarryLoad
## Kind of map: &"sandbox", &"underground", &"surface", &"hub".
var kind: StringName = &"sandbox"
