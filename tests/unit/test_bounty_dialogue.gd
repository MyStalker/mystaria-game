extends TestCase
## S11: Vespera's prompt is native 1080p UI (not the legacy root), and talking to her opens the
## dialogue panel. Her choices are offered from the ledger (yellow "?" to hand over captives) and
## run the unchanged visit_vespera() rules; her reply lists what happened.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"##############################",
]

var world: World


func _make_world() -> BountyFeature:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(4, 3)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"sandbox")
	await get_tree().process_frame
	return get_tree().get_first_node_in_group(&"bounty") as BountyFeature


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame


func test_prompt_is_native() -> void:
	var b := await _make_world()
	var hud := world.context.hud
	check(b.prompt != null, "prompt exists")
	check(hud.native_root.is_ancestor_of(b.prompt), "prompt lives in the native 1080p root")
	check(not hud.legacy_root.is_ancestor_of(b.prompt), "not in the legacy root")
	check_eq(b.prompt.get_theme_font_size("font_size"), UiTokens.FONT_BODY, "prompt uses the body size token")
	if b.post != null:
		world.rascal.global_position = b.post.global_position + Vector2(-12, 8)
		await get_tree().process_frame
		await get_tree().process_frame
		check(b.prompt.visible and b.prompt.text.begins_with("E: Talk to Dame Vespera"), "talk prompt (%s)" % b.prompt.text)
		check(b.prompt.position.y + b.prompt.size.y <= hud.hotbar.position.y, "prompt sits above the hotbar")
	await _cleanup()


func test_talking_opens_the_dialogue_and_delivers_through_a_choice() -> void:
	var b := await _make_world()
	check(b.post != null, "Vespera's post in the sandbox")
	if b.post == null:
		await _cleanup()
		return
	var combat := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(5, 3))
	runt.combatant.pool.take_damage(runt.combatant.pool.get_hp())
	runt.combatant.state = Combatant.State.INCAPACITATED
	world.context.inventory.add(Defs.item(&"rope"), 1)
	check(combat.try_overworld_capture(), "captured a runt")
	var ledger := BountyLedger.get_persistent()
	check_eq(ledger.captives.size(), 1, "one captive")

	world.rascal.global_position = b.post.global_position + Vector2(-12, 8)
	var view := b.talk_to_vespera()
	await get_tree().process_frame
	check(view != null and b.dialogue_open(), "dialogue open")
	check(not world.rascal.input_enabled, "Rascal holds still while talking")
	check(world.context.hud.native_root.is_ancestor_of(view), "dialogue is native UI")
	check(view.text_label.text.begins_with("Bring me live captives"), "her status line (%s)" % view.text_label.text)
	check_eq(view.panel.speaker_label.text, "Dame Vespera", "speaker named")
	await get_tree().process_frame
	b._process(0.0)
	check(not b.prompt.visible, "prompt hidden while talking")
	b.dialogue_runner.advance()
	await get_tree().process_frame
	var rows := view.choice_rows()
	check_eq(rows.size(), 2, "hand over + leave (no new contract to take yet)")
	check_eq(rows[0].text_label.text, "Hand over 1 captive.", "turn-in choice text")
	check_eq(rows[0].highlight, DialogueRunner.HIGHLIGHT_QUEST, "turn-in is yellow")
	check_eq((rows[0].symbols.get_child(0) as UiDialogueSymbol).glyph(), "?", "with a question mark")
	check_eq(ledger.captives.size(), 1, "nothing delivered before the choice")
	b.dialogue_runner.choose(0)
	await get_tree().process_frame
	check_eq(ledger.captives.size(), 0, "captive handed over by the rules")
	check(view.text_label.text.contains("Vespera takes 1 captive."), "her reply reports it (%s)" % view.text_label.text)
	b.dialogue_runner.advance()
	await get_tree().process_frame
	check(not b.dialogue_open(), "closes after her reply")
	check(world.rascal.input_enabled, "Rascal can move again")

	# Escape leaves the conversation.
	b.talk_to_vespera()
	await get_tree().process_frame
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	b.dialogue._unhandled_input(esc)
	check(not b.dialogue_open() and world.rascal.input_enabled, "Escape closes it")
	await _cleanup()
