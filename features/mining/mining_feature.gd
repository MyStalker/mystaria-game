class_name MiningFeature
extends Node
## Excavation feature: hold the primary action (left mouse) with a pickaxe selected and Rascal
## digs in the direction of the mouse: the first solid cell that way within the pickaxe's reach,
## once per swing_interval. The cursor does not need to be over the tile (Stalker, 2026-12-10).
## Rules live in Excavation; this node handles input cadence, the target outline and wires:
## - crack overlay (under TerrainView, on the tiles),
## - impact effects (chips, flash, debris, popups, camera nudge) in the overlay layer,
## - the held/swinging pickaxe (child of Rascal),
## - HUD: short hints ("Pickaxe worn out"), the controls line and the mining XP counter (the
##   durability bar itself is on the HUD tool bar),
## - ore dropped on the floor when the inventory is full, picked up by walking over it.
## F8 (debug_repair_tool) restores every carried tool to full durability.

const CONFIG := preload("res://features/mining/mining_config.tres")
const CrackOverlay := preload("res://features/mining/crack_overlay.gd")
const ImpactEffects := preload("res://features/mining/impact_effects.gd")
const PickaxeVisual := preload("res://features/mining/pickaxe_visual.gd")
const GroundItems := preload("res://features/mining/ground_items.gd")

const AIM_OK := Color(1.0, 0.92, 0.6, 0.85)
const AIM_REFUSED := Color(1.0, 0.35, 0.3, 0.7)

var config: MiningConfig = CONFIG
var context: WorldContext
var excavation: Excavation

## Testing/automation hooks, like Rascal's overrides: when not null they replace the mouse button
## (bool), the dig direction (Vector2) or the target cell itself (Vector2i).
var hold_override: Variant = null
var direction_override: Variant = null
var target_override: Variant = null

## Prototype mining XP counter. Kept across maps like Rascal's stats; reset_persistent_xp() for a
## fresh character (new game, tests).
static var persistent_xp := 0

var crack_overlay: Node2D
var effects: Node2D
var pickaxe_visual: Node2D
var ground_items: Node2D

var _cooldown := 0.0
var _aim_indicator: Node2D


static func reset_persistent_xp() -> void:
	persistent_xp = 0


func setup(ctx: WorldContext) -> void:
	# The counter shows everywhere, including maps without mining (the hub).
	ctx.hud.set_counter(&"mining_xp", "Mining XP", persistent_xp)
	if ctx.kind in config.excluded_kinds:
		queue_free()
		return
	context = ctx
	excavation = Excavation.new(ctx.terrain, ctx.inventory, config)

	crack_overlay = CrackOverlay.new()
	crack_overlay.name = "MiningCracks"
	ctx.terrain_view.add_child(crack_overlay)
	crack_overlay.bind(ctx.terrain, config)

	ground_items = GroundItems.new()
	ground_items.name = "MiningGroundItems"
	ctx.terrain_view.add_child(ground_items)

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

	_show_xp()

	ground_items.on_feedback = func(text: String, at: Vector2) -> void: effects.popup(text, at)
	_aim_indicator = ctx.overlay_root.get_node_or_null(^"AimIndicator")


func _exit_tree() -> void:
	if _aim_indicator != null and is_instance_valid(_aim_indicator):
		_aim_indicator.visible = true
	# Nodes added outside this feature's subtree go with it.
	if context != null and is_instance_valid(context.hud):
		context.hud.set_control_hint(&"mining", "")
	for n in [crack_overlay, effects, pickaxe_visual, ground_items]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func selected_pickaxe() -> ToolInstance:
	return context.tools.selected_of_type(ToolDef.ToolType.PICKAXE) if context else null


## Direction Rascal digs in: toward the mouse.
func dig_direction() -> Vector2:
	return direction_override if direction_override != null else context.rascal.aim_direction


## The cell the next swing would strike, or null when there is only open ground that way.
func target_cell(pick: ToolInstance) -> Variant:
	if target_override != null:
		return target_override
	return Excavation.find_target(context.terrain, context.rascal.global_position, dig_direction(), pick.def.reach_tiles)


func is_holding() -> bool:
	if hold_override != null:
		return hold_override
	# Not while the mouse is on a HUD button or window: that click is for the HUD.
	return context.rascal.input_enabled and Input.is_action_pressed(&"primary_action") \
			and not context.hud.pointer_over_ui()


func _physics_process(delta: float) -> void:
	if context == null:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	ground_items.collect_near(context.rascal.global_position, context.inventory)
	var pick := selected_pickaxe()
	pickaxe_visual.shown = pick != null
	if pick == null:
		return
	pickaxe_visual.head_color = pick.def.placeholder_color
	if is_holding() and _cooldown <= 0.0:
		swing(pick)


## Outlines the cell Rascal would dig (gold, or red when refused) instead of the cell under the
## mouse, which is no longer what mining acts on.
func _process(_delta: float) -> void:
	if context == null:
		return
	var pick := selected_pickaxe()
	context.hud.set_control_hint(&"mining", "Hold left mouse: dig toward the mouse" if pick != null else "")
	if _aim_indicator != null:
		_aim_indicator.visible = pick == null
	if pick == null:
		effects.target_cell = null
		return
	var cell: Variant = target_cell(pick)
	effects.target_cell = cell
	if cell != null:
		var status := Excavation.check_target(context.terrain, context.rascal.global_position, cell, pick.def.reach_tiles)
		var ok := status == Excavation.Status.HIT and pick.is_usable() and excavation.can_work()
		effects.target_color = AIM_OK if ok else AIM_REFUSED


## One swing at the target cell. Only a strike that lands starts the swing timer, so holding the
## button toward open ground swings the moment Rascal turns or walks up to a wall.
func swing(pick: ToolInstance) -> Excavation.StrikeResult:
	var rascal := context.rascal
	var target: Variant = target_cell(pick)
	if target == null:
		var none := Excavation.StrikeResult.new()
		none.status = Excavation.Status.NOT_SOLID
		return none
	var cell: Vector2i = target
	var result := excavation.strike(cell, pick, rascal.global_position)
	match result.status:
		Excavation.Status.HIT, Excavation.Status.BROKE:
			_cooldown = pick.def.swing_interval
			Events.tool_swung.emit(pick.def.id, rascal.global_position)
			rascal.face_toward(Grid.cell_to_world(cell))
			pickaxe_visual.swing_toward(Grid.cell_to_world(cell))
			effects.strike(cell, rascal.global_position, result.terrain)
			if result.status == Excavation.Status.BROKE:
				if result.xp > 0:
					persistent_xp += result.xp
					_show_xp()
				effects.broke(cell, result.terrain, result.drop_item, result.collected, result.overflow)
				if result.overflow > 0:
					ground_items.drop(result.drop_item, result.overflow, Grid.cell_to_world(cell))
					if context.inventory.too_heavy_to_collect(result.drop_item):
						_hint("Too heavy to carry more: %s dropped on the floor" % result.drop_item.display_name)
					else:
						_hint("Inventory full: %s dropped on the floor" % result.drop_item.display_name)
			if not pick.is_usable():
				_hint("Pickaxe worn out. Repair it at the hub anvil (F8 for a debug repair).", 3.0)
		Excavation.Status.TOOL_EXHAUSTED:
			_hint("Pickaxe worn out. Repair it at the hub anvil (F8 for a debug repair).")
		Excavation.Status.NO_WORK:
			_hint("Too tired to mine. Rest or eat.")
	return result


func _hint(text: String, seconds: float = 2.0) -> void:
	context.hud.show_hint(text, seconds)


func _show_xp() -> void:
	context.hud.set_counter(&"mining_xp", "Mining XP", persistent_xp)


## Repair (debug key, hub anvil): every carried tool back to full durability.
func repair_all() -> void:
	for t in context.tools.tools + context.inventory.stowed_tools():
		Excavation.repair(t)
	_hint("Tools repaired", 1.5)


func _unhandled_input(event: InputEvent) -> void:
	if context != null and event.is_action_pressed(&"debug_repair_tool"):
		repair_all()
		get_viewport().set_input_as_handled()
