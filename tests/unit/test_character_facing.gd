extends TestCase
## Four-way facing (Stalker, 2026-12-12): every character has down, up, left and right images at
## stable asset IDs, the facing rule picks a direction without flicker on diagonals, and enemies and
## NPCs draw from the shared sprite registry.


func test_every_character_has_four_facings_at_stable_ids() -> void:
	for c: StringName in CharacterSprites.CHARACTERS:
		for d: int in FacingDir.ALL:
			var id := String(CharacterSprites.asset_id(c, d))
			check_eq(id, "char_%s_%s" % [c, FacingDir.NAMES[d]], "asset id for %s" % id)
			check_eq(CharacterSprites.asset_path(c, d), "res://assets/characters/%s/%s.png" % [c, id], "path for %s" % id)
			var tex := CharacterSprites.texture_for(c, d)
			check(tex != null, "%s exists" % id)
			if tex != null:
				var tiles := 2 if c == &"kharak" else 1
				check_eq(tex.get_size(), Vector2(64, 96) * tiles, "%s canvas" % id)


func test_facing_rule_picks_dominant_axis_and_sticks_on_diagonals() -> void:
	check_eq(FacingDir.from_vector(Vector2.UP), FacingDir.UP, "up")
	check_eq(FacingDir.from_vector(Vector2.DOWN, FacingDir.UP), FacingDir.DOWN, "down")
	check_eq(FacingDir.from_vector(Vector2(-3, 1)), FacingDir.LEFT, "mostly left")
	check_eq(FacingDir.from_vector(Vector2(3, -1), FacingDir.UP), FacingDir.RIGHT, "mostly right")
	check_eq(FacingDir.from_vector(Vector2(1, 1.1), FacingDir.RIGHT), FacingDir.RIGHT, "near diagonal keeps the side view")
	check_eq(FacingDir.from_vector(Vector2(1.1, 1), FacingDir.DOWN), FacingDir.DOWN, "near diagonal keeps down")
	check_eq(FacingDir.from_vector(Vector2(1, 1), FacingDir.UP), FacingDir.RIGHT, "turning from the opposite way prefers the side")
	check_eq(FacingDir.from_vector(Vector2.ZERO, FacingDir.LEFT), FacingDir.LEFT, "zero keeps the facing")
	for d: int in FacingDir.ALL:
		check_eq(FacingDir.from_vector(FacingDir.to_vector(d), FacingDir.opposite(d)), d, "round trip %s" % FacingDir.name_of(d))


func test_enemies_use_their_character_sprites_and_face_four_ways() -> void:
	var ids := { &"runt": &"kobold_runt", &"miner": &"kobold_miner", &"hunter": &"kobold_hunter", &"kharak": &"kharak" }
	for id: StringName in ids:
		var def: EnemyDef = load("res://data/combat/enemies/%s.tres" % id)
		var a := EnemyActor.new()
		a.combatant = Combatant.from_enemy(def, StringName("test_%s" % id))
		check_eq(a.character_id(), ids[id], "%s draws %s" % [id, ids[id]])
		add_child(a)
		a.global_position = Vector2(100, 100)
		a.face_toward(Vector2(100, 40))
		check_eq(a.facing, FacingDir.UP, "%s faces up" % id)
		a.face_toward(Vector2(20, 104))
		check_eq(a.facing, FacingDir.LEFT, "%s faces left" % id)
		a.face_toward(Vector2(180, 98))
		check_eq(a.facing, FacingDir.RIGHT, "%s faces right" % id)
		a.face_toward(Vector2(102, 190))
		check_eq(a.facing, FacingDir.DOWN, "%s faces down" % id)
		await get_tree().process_frame
		a.queue_free()


func test_npcs_look_at_rascal_when_he_comes_close() -> void:
	var player := Node2D.new()
	player.add_to_group(&"player")
	add_child(player)
	var vespera := VesperaPost.new()
	add_child(vespera)
	vespera.global_position = Vector2(500, 500)
	player.global_position = Vector2(2000, 2000)
	await get_tree().process_frame
	check_eq(vespera.npc_facing, FacingDir.DOWN, "faces down while Rascal is far away")
	player.global_position = vespera.global_position + VesperaPost.NPC_FEET + Vector2(-70, 5)
	await get_tree().process_frame
	check_eq(vespera.npc_facing, FacingDir.LEFT, "turns left toward Rascal")
	player.global_position = vespera.global_position + VesperaPost.NPC_FEET + Vector2(4, -80)
	await get_tree().process_frame
	check_eq(vespera.npc_facing, FacingDir.UP, "turns up toward Rascal")
	var stall := ShopStall.new()
	add_child(stall)
	stall.global_position = Vector2(900, 500)
	player.global_position = stall.global_position + ShopStall.NPC_FEET + Vector2(80, 0)
	await get_tree().process_frame
	check_eq(stall.npc_facing, FacingDir.RIGHT, "Mel turns right toward Rascal")
	vespera.queue_free()
	stall.queue_free()
	player.queue_free()
