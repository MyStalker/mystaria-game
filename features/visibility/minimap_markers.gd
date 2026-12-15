class_name MinimapMarkers
extends RefCounted
## Builds the minimap's I3 marker list from what other features already show in the world.
## Presentation only: it reads public state and never changes it. Markers obey the minimap's
## rule of showing only what Rascal knows: places (Vespera's post, exits) appear once their cell
## has been seen; quest targets appear only while their cell is in sight.
##
## Kinds:
##   quest    active objective: a visible enemy of the active contract's archetype, or Dame
##            Vespera's post when the next contract waits to be accepted
##   turnin   Dame Vespera's post while Rascal escorts captives to hand in
##   captive  each captive walking behind Rascal (rope)
##   exit     a way out: the cave's exit door, the ladder up, a door back to the hub
## Quest and turn-in markers pin to the disc's rim when out of range (`pin`), so the way back to
## Vespera is never lost; the others simply clip. Draw order (list order) puts the most useful on
## top: exits, captives, quest targets, Vespera's post; the player arrow is drawn last of all.

## HubStation ids that are ways out of the current map.
const EXIT_STATIONS: Array[StringName] = [&"way_out", &"hub_door"]


static func gather(minimap: Minimap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if minimap == null or minimap.vis == null or not minimap.is_inside_tree():
		return out
	var tree := minimap.get_tree()
	_exits(minimap, out)
	_bounty(minimap, tree, out)
	return out


static func _known(minimap: Minimap, world_pos: Vector2) -> bool:
	return minimap.vis.is_explored(Grid.world_to_cell(world_pos))


static func _seen_now(minimap: Minimap, world_pos: Vector2) -> bool:
	return minimap.vis.is_visible(Grid.world_to_cell(world_pos))


static func _exits(minimap: Minimap, out: Array[Dictionary]) -> void:
	# Rascal lives in the world's Props layer, beside the doors and stations.
	var props: Node = minimap.rascal.get_parent() if minimap.rascal != null else null
	if props == null:
		return
	for n in props.get_children():
		var is_exit := n is ExitDoor or (n is HubStation and EXIT_STATIONS.has((n as HubStation).id))
		if is_exit and _known(minimap, (n as Node2D).global_position):
			out.append({ kind = &"exit", pos = (n as Node2D).global_position, pin = false })


static func _bounty(minimap: Minimap, tree: SceneTree, out: Array[Dictionary]) -> void:
	var bounty := tree.get_first_node_in_group(&"bounty")
	if bounty == null or not ("ledger" in bounty) or bounty.ledger == null:
		return
	var ledger: BountyLedger = bounty.ledger
	var post: Node2D = bounty.get("post")
	var active: ContractDef = ledger.active()
	var escorts: Array = bounty.call("escort_actors") if bounty.has_method("escort_actors") else []
	for a in escorts:
		if is_instance_valid(a):
			out.append({ kind = &"captive", pos = (a as Node2D).global_position, pin = false })
	if active != null:
		for n in tree.get_nodes_in_group(&"combat_enemies"):
			var a := n as EnemyActor
			if a == null or a.combatant == null or a.combatant.def == null or escorts.has(a):
				continue
			if a.combatant.def.id != active.target_enemy:
				continue
			if a.combatant.state == Combatant.State.DEAD or a.combatant.state == Combatant.State.CAPTURED:
				continue
			if _seen_now(minimap, a.global_position):
				out.append({ kind = &"quest", pos = a.global_position, pin = false })
	if post != null and is_instance_valid(post) and _known(minimap, post.global_position):
		if not ledger.captives.is_empty():
			out.append({ kind = &"turnin", pos = post.global_position, pin = true })
		elif active == null and ledger.next_offer() != null:
			out.append({ kind = &"quest", pos = post.global_position, pin = true })
