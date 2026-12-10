class_name MiningFeature
extends Node
## Excavation feature: hold the primary action (left mouse) with a pickaxe selected to swing at
## the cell under the cursor, once per the pickaxe's swing_interval. Rules live in Excavation;
## this node handles input cadence, aim feedback and wires the presentation nodes:
## - crack overlay (under TerrainView, on the tiles),
## - impact effects (chips, flash, debris, popups, camera nudge) in the overlay layer,
## - the held/swinging pickaxe (child of Rascal),
## - a HUD panel with durability.
## F8 (debug_repair_tool) restores every carried tool to full durability.

const CONFIG := preload("res://features/mining/mining_config.tres")
const CrackOverlay := preload("res://features/mining/crack_overlay.gd")
const ImpactEffects := preload("res://features/mining/impact_effects.gd")
const PickaxeVisual := preload("res://features/mining/pickaxe_visual.gd")
const MiningPanel := preload("res://features/mining/mining_panel.gd")

const AIM_OK := Color(1.0, 0.92, 0.6, 0.85)
const AIM_REFUSED := Color(1.0, 0.35, 0.3, 0.7)

var config: MiningConfig = CONFIG
var context: WorldContext
var excavation: Excavation

## Testing/automation hooks, like Rascal's overrides: when not null they replace the mouse button
## (bool) and the mouse-targeted cell (Vector2i).
var hold_override: Variant = null
var target_override: Variant = null

var crack_overlay: Node2D
var effects: Node2D
var pickaxe_visual: Node2D
var panel: PanelContainer

var _cooldown := 0.0
var _aim_indicator: Node2D


func setup(ctx: WorldContext) -> void:
	if ctx.kind in config.excluded_kinds:
		queue_free()
		return
	context = ctx
	excavation = Excavation.new(ctx.terrain, ctx.inventory, config)

	crack_overlay = CrackOverlay.new()
	crack_overlay.name = "MiningCracks"
	ctx.terrain_view.add_child(crack_overlay)
	crack_overlay.bind(ctx.terrain, config)

	effects = ImpactEffects.new()
	effects.name = "MiningEffects"
	effects.config = config
	effects.camera = ctx.camera
	ctx.overlay_root.add_child(effects)

	pickaxe_visual = PickaxeVisual.new()
	pickaxe_visual.name = "Pickaxe"
	pickaxe_visual.rascal = ctx.rascal
	pickaxe_visual.config = config
	ctx.rascal.add_child(pickaxe_visual)

	panel = MiningPanel.new()
	panel.name = "MiningPanel"
	panel.tools = ctx.tools
	panel.excavation = excavation
	ctx.hud.add_panel(panel)

	_aim_indicator = ctx.overlay_root.get_node_or_null(^"AimIndicator")


func _exit_tree() -> void:
	# Nodes added outside this feature's subtree go with it.
	for n in [crack_overlay, effects, pickaxe_visual, panel]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func selected_pickaxe() -> ToolInstance:
	return context.tools.selected_of_type(ToolDef.ToolType.PICKAXE) if context else null


func target_cell() -> Vector2i:
	return target_override if target_override != null else context.rascal.aim_cell


func is_holding() -> bool:
	if hold_override != null:
		return hold_override
	return context.rascal.input_enabled and Input.is_action_pressed(&"primary_action")


func _physics_process(delta: float) -> void:
	if context == null:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	var pick := selected_pickaxe()
	pickaxe_visual.shown = pick != null
	if pick == null:
		return
	pickaxe_visual.head_color = pick.def.placeholder_color
	if is_holding() and _cooldown <= 0.0:
		swing(pick)


func _process(_delta: float) -> void:
	if context == null or _aim_indicator == null:
		return
	var pick := selected_pickaxe()
	if pick == null:
		return
	var cell := target_cell()
	var status := Excavation.check_target(context.terrain, context.rascal.global_position, cell, pick.def.reach_tiles)
	if status == Excavation.Status.HIT:
		_aim_indicator.set("color", AIM_OK if pick.is_usable() and excavation.can_work() else AIM_REFUSED)
	elif status != Excavation.Status.NOT_SOLID:
		_aim_indicator.set("color", AIM_REFUSED)


## One swing at the target cell. Only a strike that lands starts the swing timer, so holding the
## button over open ground or an out-of-reach wall swings the moment a valid target is aimed at.
func swing(pick: ToolInstance) -> Excavation.StrikeResult:
	var rascal := context.rascal
	var cell := target_cell()
	var result := excavation.strike(cell, pick, rascal.global_position)
	match result.status:
		Excavation.Status.HIT, Excavation.Status.BROKE:
			_cooldown = pick.def.swing_interval
			Events.tool_swung.emit(pick.def.id, rascal.global_position)
			rascal.face_toward(Grid.cell_to_world(cell))
			pickaxe_visual.swing_toward(Grid.cell_to_world(cell))
			effects.strike(cell, rascal.global_position, result.terrain)
			if result.status == Excavation.Status.BROKE:
				effects.broke(cell, result.terrain, result.drop_item, result.collected, result.lost)
				if result.lost > 0:
					panel.show_hint("Inventory full: %s left behind" % result.drop_item.display_name)
			if not pick.is_usable():
				panel.show_hint("Pickaxe worn out (F8 debug repair)", 3.0)
		Excavation.Status.TOOL_EXHAUSTED:
			panel.show_hint("Pickaxe worn out (F8 debug repair)")
		Excavation.Status.NO_WORK:
			panel.show_hint("Too tired to mine. Rest or eat.")
	return result


## Debug repair: every carried tool back to full durability.
func repair_all() -> void:
	for t in context.tools.tools:
		Excavation.repair(t)
	panel.show_hint("Tools repaired", 1.5)


func _unhandled_input(event: InputEvent) -> void:
	if context != null and event.is_action_pressed(&"debug_repair_tool"):
		repair_all()
		get_viewport().set_input_as_handled()
