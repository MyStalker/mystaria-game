class_name BountyFeature
extends Node
## Captives and Dame Vespera's bounty contracts (Assignment 002, Milestone 2). Presentation and
## integration only: the rules live in core/combat/bounty_ledger.gd (persistent across maps).
##
## - Rascal begins with one rope (given once per character).
## - Captured enemies are persistent entities: they walk behind Rascal (breadcrumb trail), come
##   along between maps, and stand still during tactical combat. No carrying limit is imposed
##   (transport capacity is an open design question; no punitive logistics assumed).
## - Delivery is to Dame Vespera only: a placeholder guard post in the start area. E there delivers
##   every captive, completes the active contract when it is satisfied (contract XP once) and
##   accepts the next one.
## - The capture tutorial appears the first time an enemy becomes eligible for capture.
## - A small HUD panel tracks the active contract, ropes, captives, silver and XP.

const GROUP := &"bounty"
## How close Rascal must be to Vespera to talk to her (tiles).
const POST_RANGE_TILES := 1.6
## Distance between captives in the line behind Rascal (pixels).
const ESCORT_SPACING := 20.0
const TRAIL_MAX := 400

var context: WorldContext
var ledger: BountyLedger
var combat: Node
var post: VesperaPost
var panel: Label
var prompt: Label
var tutorial: PanelContainer
var _tutorial_t := 0.0
var _message := ""
var _message_t := 0.0
## Rascal's recent positions, newest first.
var _trail: Array[Vector2] = []


func setup(ctx: WorldContext) -> void:
	name = "Bounty"
	context = ctx
	add_to_group(GROUP)
	ledger = BountyLedger.get_persistent()
	if not ledger.starting_kit_given:
		ledger.starting_kit_given = true
		var rope := _rope()
		if rope != null and ledger.config.starting_ropes > 0:
			context.inventory.add(rope, ledger.config.starting_ropes)
	panel = Label.new()
	panel.name = "BountyPanel"
	# Quest information uses the display face (UiTokens.FONT_DISPLAY, swappable in one place).
	panel.add_theme_font_override("font", UiTheme.display_font())
	panel.add_theme_font_size_override("font_size", 11)
	panel.add_theme_color_override("font_color", Color("ffe7a6"))
	panel.add_theme_color_override("font_outline_color", Color.BLACK)
	panel.add_theme_constant_override("outline_size", 4)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context.hud.add_panel(panel)
	prompt = Label.new()
	prompt.name = "BountyPrompt"
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt.position.y -= 90
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 14)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 4)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context.hud.add_layer_child(prompt)
	tutorial = _make_tutorial()
	context.hud.add_layer_child(tutorial)
	Events.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)
	Events.enemy_incapacitated.connect(_on_enemy_incapacitated)
	Events.enemy_captured.connect(_on_enemy_captured)


func _exit_tree() -> void:
	for sig in [[Events.enemy_incapacitated, _on_enemy_incapacitated], [Events.enemy_captured, _on_enemy_captured]]:
		if sig[0].is_connected(sig[1]):
			sig[0].disconnect(sig[1])
	for n in [panel, prompt, tutorial, post]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _on_world_ready(_ctx: WorldContext) -> void:
	combat = get_tree().get_first_node_in_group(&"combat")
	# Captives travelling with Rascal arrive with him.
	if combat != null:
		var i := 0
		for k in ledger.captives:
			i += 1
			var a: EnemyActor = combat.spawn_captive(k.combatant, context.rascal.global_position + Vector2(-ESCORT_SPACING * i, 0))
			a.escorting = true
	# The start area is the test hub now; the practice room keeps a post too for quick tests.
	if context.kind == &"hub" or context.kind == &"sandbox":
		_place_post()


func _rope() -> ItemDef:
	return Defs.item(&"rope") if Defs.has_item(&"rope") else null


func ropes() -> int:
	var r := _rope()
	return context.inventory.count(r) if r != null else 0


# --- Vespera's post -------------------------------------------------------------------------

func _place_post() -> void:
	var map := context.terrain
	var fixed: Variant = map.metadata.get("vespera_post_cell")
	if fixed != null:
		_spawn_post(fixed)
		return
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	var avoid: Array[Vector2] = []
	var props: Node2D = context.world.get_node_or_null(^"Props") if context.world else null
	if props != null:
		for n in props.get_children():
			if n is Node2D and n != context.rascal:
				avoid.append(n.global_position)
	var blocked := {}
	for c in map.metadata.get("obstacles", []):
		blocked[c] = true
	var seen := { spawn: true }
	var q: Array[Vector2i] = [spawn]
	var head := 0
	var best: Variant = null
	var best_err := INF
	while head < q.size():
		var cell := q[head]
		head += 1
		var d := Vector2(cell - spawn).length()
		if d <= 8.0 and cell.x >= spawn.x:
			var clear := true
			for p in avoid:
				if p.distance_to(Grid.cell_to_world(cell)) < Grid.TILE_SIZE * 2.5:
					clear = false
					break
			if clear and absf(d - 4.0) < best_err:
				best_err = absf(d - 4.0)
				best = cell
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = cell + off
			if seen.has(n) or not map.in_bounds(n) or map.is_solid(n) or blocked.has(n):
				continue
			seen[n] = true
			q.append(n)
	if best == null:
		return
	_spawn_post(best)


func _spawn_post(cell: Vector2i) -> void:
	var props: Node2D = context.world.get_node_or_null(^"Props") if context.world else null
	post = VesperaPost.new()
	post.name = "VesperaPost"
	post.position = Grid.cell_to_world(cell)
	(props if props != null else context.overlay_root).add_child(post)


func post_in_range() -> bool:
	return post != null and context.rascal.global_position.distance_to(post.global_position) <= POST_RANGE_TILES * Grid.TILE_SIZE


## Talks to Vespera: hands over every captive, completes the active contract if satisfied, then
## accepts the next. Returns the delivery result (see BountyLedger.deliver_all) plus "accepted".
func visit_vespera() -> Dictionary:
	var res := ledger.deliver_all()
	var rope := _rope()
	if res.delivered > 0:
		_remove_escort_actors()
		if res.ropes_returned > 0 and rope != null:
			context.inventory.add(rope, res.ropes_returned)
		Events.captives_delivered.emit(res.delivered)
		Audio.play(&"resource_collect", post.global_position if post else context.rascal.global_position)
	var lines: PackedStringArray = []
	if res.delivered > 0:
		lines.append("Vespera takes %d captive%s." % [res.delivered, "" if res.delivered == 1 else "s"])
	for c: ContractDef in res.completed:
		lines.append("Contract complete: %s (+%d silver, +%d XP)." % [c.title, c.silver, res.xp])
		Events.bounty_contract_completed.emit(c.id)
	res.accepted = null
	var acc := ledger.accept_next()
	if not acc.is_empty():
		res.accepted = acc.contract
		if acc.ropes > 0 and rope != null:
			context.inventory.add(rope, acc.ropes)
		lines.append("New contract: %s (+%d rope%s)." % [acc.contract.title, acc.ropes, "" if acc.ropes == 1 else "s"])
	if lines.is_empty():
		var c := ledger.active()
		lines.append(("Bring me live captives: %s." % c.title.to_lower()) if c else "Every contract is complete. Well done, Rascal.")
	_flash("  ".join(lines))
	return res


func _remove_escort_actors() -> void:
	if combat == null:
		return
	for a in combat.enemies.duplicate():
		if a.combatant.state == Combatant.State.CAPTURED and ledger.delivered_ids.has(a.combatant.id):
			combat.enemies.erase(a)
			a.queue_free()


# --- Escorts --------------------------------------------------------------------------------

func escort_actors() -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	if combat == null:
		return out
	for k in ledger.captives:
		for a in combat.enemies:
			if a.combatant == k.combatant:
				out.append(a)
				break
	return out


func _physics_process(delta: float) -> void:
	if context == null:
		return
	var r := context.rascal
	if _trail.is_empty() or _trail[0].distance_to(r.global_position) >= 3.0:
		_trail.push_front(r.global_position)
		if _trail.size() > TRAIL_MAX:
			_trail.resize(TRAIL_MAX)
	if combat != null and combat.in_combat:
		return
	var i := 0
	for a in escort_actors():
		i += 1
		a.escorting = true
		var goal := _trail_point(ESCORT_SPACING * i)
		var before := a.global_position
		a.global_position = a.global_position.lerp(goal, minf(1.0, delta * 8.0))
		if a.global_position.distance_to(before) > 0.2:
			a.facing = FacingDir.from_vector(a.global_position - before, a.facing)
		a.combatant.cell = Grid.world_to_cell(a.global_position)


## Point `dist` pixels behind Rascal along his recent path.
func _trail_point(dist: float) -> Vector2:
	if _trail.is_empty():
		return context.rascal.global_position
	var left := dist
	for j in range(1, _trail.size()):
		var seg := _trail[j - 1].distance_to(_trail[j])
		if seg >= left:
			return _trail[j - 1].move_toward(_trail[j], left)
		left -= seg
	return _trail[_trail.size() - 1]


# --- Input, HUD, tutorial -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if context == null or not event.is_action_pressed(&"interact") or not context.rascal.input_enabled:
		return
	if post_in_range():
		get_viewport().set_input_as_handled()
		visit_vespera()


func _process(delta: float) -> void:
	if context == null:
		return
	_message_t = maxf(0.0, _message_t - delta)
	var in_combat: bool = combat != null and combat.in_combat
	var c := ledger.active()
	var lvl := ledger.progression.level()
	var lines: PackedStringArray = []
	if c != null:
		lines.append("Bounty: %s  %d/%d delivered, %d with you" % [c.title, ledger.progress(c), c.required, ledger.escorted_of(c.target_enemy)])
	elif ledger.next_offer() != null:
		lines.append("Bounty: report to Dame Vespera for the next contract")
	else:
		lines.append("Bounty: all contracts complete")
	lines.append("Ropes %d   Captives %d   Silver %d   XP %d (level %d, %d to next)" % [ropes(), ledger.captives.size(),
		ledger.silver_earned, ledger.progression.xp, lvl, CombatRules.xp_for_level(lvl + 1) - ledger.progression.xp])
	panel.text = "\n".join(lines)
	if post != null:
		post.highlighted = post_in_range()
	var p := ""
	if _message_t > 0.0:
		p = _message
	elif not in_combat and post_in_range():
		p = "E: Talk to Dame Vespera" + (" (deliver %d captive%s)" % [ledger.captives.size(), "" if ledger.captives.size() == 1 else "s"] if not ledger.captives.is_empty() else "")
	elif not in_combat and combat != null and combat.capture_candidate() != null:
		p = "E: Capture (%d rope%s)" % [ropes(), "" if ropes() == 1 else "s"] if ropes() > 0 else "No rope left to capture her"
	prompt.text = p
	prompt.visible = p != ""
	if _tutorial_t > 0.0:
		_tutorial_t -= delta
		tutorial.visible = _tutorial_t > 0.0


func _flash(t: String) -> void:
	_message = t
	_message_t = 4.0


func _on_enemy_incapacitated(_pos: Vector2) -> void:
	if ledger.capture_tutorial_shown or ropes() <= 0:
		return
	show_capture_tutorial()


func show_capture_tutorial() -> void:
	ledger.capture_tutorial_shown = true
	tutorial.visible = true
	_tutorial_t = 12.0


func _on_enemy_captured(id: StringName, _archetype: StringName) -> void:
	_tutorial_t = minf(_tutorial_t, 0.01)
	if combat != null:
		for a in combat.enemies:
			if a.combatant.id == id:
				a.escorting = not combat.in_combat


func _make_tutorial() -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "CaptureTutorial"
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.position.y += 110
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.07, 0.12, 0.9)
	bg.border_color = Color("cbb27a")
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", bg)
	var l := Label.new()
	l.text = "Capture\nThis kobold is incapacitated and can be taken alive for Dame Vespera's bounty.\n" \
		+ "In combat: stand next to her and choose Capture (taking the rope from your pack costs 1 action,\n" \
		+ "tying her costs 1 more). Out of combat: press E beside her. Captives follow you until you deliver\n" \
		+ "them to Vespera in the start area. Hitting her again may kill her."
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("f2ead6"))
	p.add_child(l)
	p.visible = false
	return p
