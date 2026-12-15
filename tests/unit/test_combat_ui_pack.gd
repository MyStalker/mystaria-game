extends TestCase
## Combat UI pack 1.1 (docs/combat_ui_pack): every runtime texture resolves, the hotbar, pips,
## End Turn, initiative portraits (question-mark placeholders, missing-art fallback, frames,
## current-turn overlay, badges), the d20 log mark, the minimalist bars and the item icons are wired
## in the running tactical HUD.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"############",
	"#..........#",
	"#..........#",
	"#..........#",
	"############",
]
const UI_IDS := [
	"ui_action_slot_normal", "ui_action_slot_hover", "ui_action_slot_pressed",
	"ui_action_slot_selected", "ui_action_slot_disabled", "ui_action_slot_focused",
	"icon_action_quick_attack", "icon_action_full_attack", "icon_action_dash",
	"icon_action_double_dash", "icon_action_half_parry", "icon_action_full_parry",
	"icon_action_support", "icon_action_capture", "icon_action_end_turn", "icon_action_cancel",
	"ui_pip_action_full", "ui_pip_action_empty", "ui_pip_action_preview",
	"ui_pip_offensive_full", "ui_pip_offensive_empty", "ui_pip_offensive_preview",
	"ui_cost_pip_small",
	"ui_button_end_turn_normal", "ui_button_end_turn_hover", "ui_button_end_turn_pressed",
	"ui_button_end_turn_disabled", "ui_button_end_turn_focused",
	"ui_portrait_frame_party", "ui_portrait_frame_enemy", "ui_portrait_overlay_current",
	"ui_badge_state_incapacitated", "ui_badge_state_dead", "ui_badge_state_knocked_out",
	"ui_badge_state_captured",
	"ui_hotbar_divider_vertical", "icon_log_d20", "ui_hit_chance_plate",
	"ui_bar_frame_gold", "ui_bar_track_dark", "ui_bar_fill_health", "ui_bar_fill_mana",
	"ui_bar_fill_shimmer", "ui_bar_fill_hydration", "ui_bar_fill_nourishment",
	"ui_bar_fill_working_stamina", "ui_bar_overlay_sprint",
	"icon_resource_health", "icon_resource_mana", "icon_resource_shimmer",
	"icon_resource_hydration", "icon_resource_nourishment", "icon_resource_working_stamina",
]
const PORTRAITS := ["portrait_rascal", "portrait_kobold_runt", "portrait_kobold_miner", "portrait_kobold_hunter"]
const ITEMS := ["rope", "wooden_support", "sword", "basic_pickaxe", "prospector", "trufula_root", "coal", "tungsten_ore"]

var world: World
var feature: CombatFeature


func test_every_runtime_texture_resolves_at_its_size() -> void:
	for id: String in UI_IDS:
		check(UiTheme.tex(id) != null, "texture %s resolves" % id)
	check_eq(UiTheme.tex("ui_action_slot_normal").get_size(), Vector2(64, 64), "action slot 64x64")
	check_eq(UiTheme.tex("icon_action_dash").get_size(), Vector2(48, 48), "action symbol 48x48")
	check_eq(UiTheme.tex("ui_button_end_turn_normal").get_size(), Vector2(96, 96), "End Turn 96x96")
	check_eq(UiTheme.tex("ui_bar_fill_health").get_size(), Vector2(256, 24), "bar layer 256x24")
	for id: String in PORTRAITS:
		var t := UiTheme.portrait(id)
		check(t != null and t.get_size() == Vector2(72, 72), "%s is a 72x72 portrait" % id)
	for id: String in ITEMS:
		check(UiTheme.item_icon_by_id(id) != null, "item_%s icon resolves" % id)
	# Previously approved art is untouched.
	check(UiTheme.item_icon_by_id("iron_ore") != null, "iron ore icon kept")
	check(UiTheme.item_icon_by_id("boughsteel_pickaxe") != null, "Boughsteel pickaxe icon kept")


func test_portrait_ids_and_missing_art_fallback() -> void:
	var defs := { &"runt": "portrait_kobold_runt", &"miner": "portrait_kobold_miner", &"hunter": "portrait_kobold_hunter" }
	for id: StringName in defs:
		var def: EnemyDef = load("res://data/combat/enemies/%s.tres" % id)
		check_eq(String(def.portrait), defs[id], "%s keeps its stable portrait id" % id)
	var kharak: EnemyDef = load("res://data/combat/enemies/kharak.tres")
	check_eq(String(kharak.portrait), "", "Kharak has no portrait art yet")
	check(UiTheme.portrait("", false) != null, "missing art falls back to a question mark (hostile)")
	check(UiTheme.portrait("portrait_does_not_exist", true) != null, "unknown id falls back (party)")


func test_action_slot_states_and_cost_pips() -> void:
	var s := UiActionSlot.new()
	s.toggle_mode = true
	add_child(s)
	check_eq(s.visual_state(), &"normal", "normal")
	s.button_pressed = true
	check_eq(s.visual_state(), &"selected", "toggled on reads as selected")
	s.disabled = true
	check_eq(s.visual_state(), &"disabled", "disabled wins")
	check_eq(s.get_combined_minimum_size(), Vector2(64, 64), "fixed 64x64 hit region")
	s.queue_free()


func test_bar_fill_is_clipped_never_scaled() -> void:
	var b := UiResourceBar.new()
	b.size = Vector2(300, 24)
	b.max_value = 100
	b.value = 0
	check_near(b.fill_clip_x(), 2.0, 0.01, "0%: nothing past the rim")
	b.value = 50
	check_near(b.fill_clip_x(), 2.0 + 296.0 * 0.5, 0.01, "50%: clipped at the real ratio")
	b.value = 100
	check_near(b.fill_clip_x(), 298.0, 0.01, "100%: the whole interior")
	b.kind = &"shimmer_guard"
	check_eq(b.fill_id(), "ui_bar_fill_shimmer", "Shimmer Guard uses the purple shimmer fill")
	b.free()


func test_tactical_hud_uses_the_pack() -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(3, 2))
	feature.spawn_enemy(feature.enemy_def(&"miner"), Vector2i(8, 1))
	var belt := world.context.tools
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)
	feature.dice_script = [15, 20, 1, 1]  # opening hit; Rascal acts first
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(3, 2)
	feature.start_swing()
	await physics_frames(40)
	check(feature.in_combat, "combat started")
	await get_tree().process_frame
	var hud = feature.hud
	var bar: HudHotbar = world.context.hud.hotbar
	# Hotbar: the Combat tab with every action as an icon slot with cost pips, Cancel, End Turn.
	check_eq(bar.current_tab(), &"combat", "combat opens the Combat tab")
	check(not bar.tab_buttons.has(&"tools"), "the overworld Tools tab is closed in combat")
	check(bar.tab_buttons.has(&"wakecraft"), "Wakecraft tab ready")
	for id in HotbarLayout.DEFAULT_COMBAT:
		var i := bar.layout.find(&"combat", &"action", id)
		check(i >= 0 and i < HotbarLayout.COLUMNS, "%s on the top row" % id)
		if i < 0:
			continue
		var slot: UiHotbarSlot = bar.slots[i]
		check(slot.icon_id != "" and UiTheme.tex(slot.icon_id) != null, "%s has its symbol" % id)
		check_eq(slot.cost, feature.action_cost(id), "%s shows its live cost" % id)
		check_eq(slot.key_text, Keybinds.key_label(Keybinds.NUMBER_ROW[i]), "%s on number key %d" % [id, i + 1])
	check_eq(bar.end_turn_button.texture_normal, UiTheme.tex("ui_button_end_turn_normal"), "round End Turn button")
	check(bar.cancel_button.icon_id == "icon_action_cancel", "Cancel slot")
	var dividers := bar.find_children("*", "TextureRect", true, false).filter(func(r: TextureRect) -> bool:
		return r.texture == UiTheme.tex("ui_hotbar_divider_vertical") and r.is_visible_in_tree())
	# v05 dock (Stalker's HUD brief): one divider between the hands and the grid; the old second
	# divider before End Turn is gone, End Turn sits in its own inner box.
	check_eq(dividers.size(), 1, "the hand divider texture")
	# Initiative row: placeholders in the slots, live names, current-turn overlay.
	var ids := []
	var current := 0
	for cell in hud._portraits.get_children():
		var p: UiInitiativePortrait = cell.get_node("Portrait")
		ids.append(p.portrait_id)
		if p.current:
			current += 1
	check(ids.has("portrait_rascal"), "Rascal's portrait id in the row")
	check(ids.has("portrait_kobold_runt"), "runt's portrait id in the row")
	check_eq(current, 1, "exactly one current-turn overlay")
	# Badge follows state.
	runt.combatant.state = Combatant.State.INCAPACITATED
	await get_tree().process_frame
	var badge := ""
	for cell in hud._portraits.get_children():
		if cell.get_meta(&"combatant") == runt.combatant:
			badge = (cell.get_node("Portrait") as UiInitiativePortrait).badge_id()
	check_eq(badge, "ui_badge_state_incapacitated", "incapacitated badge on the runt")
	runt.combatant.state = Combatant.State.ACTIVE
	# Pips: hovering a two-action command previews two pips.
	await _wait_player_turn()
	bar.hover_cost = 2
	await get_tree().process_frame
	check(hud.pip_states().has("preview"), "pips show the preview look while hovering (%s)" % [hud.pip_states()])
	bar.hover_cost = 0
	# Log: dice lines carry the d20 mark.
	check(hud.log_text().contains("d20"), "dice rolls logged")
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame


func _wait_player_turn() -> void:
	for i in 600:
		if feature.is_player_turn() and not feature.is_busy():
			return
		await get_tree().physics_frame


func test_inspect_panel_and_flow_mode_button() -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	FlowMode.reset()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(3, 2))
	var belt := world.context.tools
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)
	feature.dice_script = [15, 20, 1, 1]
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(3, 2)
	feature.start_swing()
	await physics_frames(40)
	await _wait_player_turn()
	var hud = feature.hud
	var panel: CombatInspectPanel = hud.inspect_panel()
	check(not panel.visible, "no panel until a portrait is hovered or clicked")
	# Rascal (the selected character): exact values.
	feature.highlight_combatant(feature.encounter.player())
	await get_tree().process_frame
	await get_tree().process_frame
	check(panel.visible and panel.exact, "Rascal's panel shows exact values (%s, %s)" % [panel.visible, panel.exact])
	var hp := panel.find_child("Body", true, false).get_child(0).get_child(1) as UiResourceBar
	check(hp.value_text.contains("/"), "exact health on Rascal (%s)" % hp.value_text)
	check(UiTheme.tex(UiTokens.INFO_PANEL) != null and panel.size == UiTokens.INFO_PANEL_SIZE, "R1 art at 300x240")
	# An enemy: condition words, no numbers.
	feature.highlight_combatant(runt.combatant)
	await get_tree().process_frame
	check(panel.visible and not panel.exact, "runt's panel hides exact values")
	check(not hp.value_text.is_empty() and not hp.value_text.contains("/"), "condition words on the runt (%s)" % hp.value_text)
	var info := ""
	for cell in hud._portraits.get_children():
		if cell.get_meta(&"combatant") == runt.combatant:
			info = (cell.get_node("Info") as Label).text
	check(not info.contains("/"), "no exact HP under an enemy portrait (%s)" % info)
	var view: Rect2 = hud.get_global_rect()
	check(view.encloses(panel.get_global_rect()), "panel on screen")
	# Clicking pins it; hovering away keeps it.
	feature.highlight_combatant(null)
	hud.pinned = runt.combatant
	await get_tree().process_frame
	check(panel.visible and panel.combatant == runt.combatant, "pinned combatant stays inspected")
	# Flow Mode: the button shows the state; clicking it opens the settings (N05), where the
	# master switch turns it on.
	var bar: HudHotbar = world.context.hud.hotbar
	check(bar.flow_button.is_visible_in_tree(), "Flow Mode button on the hotbar")
	check_eq(bar.flow_button.text, "Flow: Off", "off by default")
	bar.flow_button.pressed.emit()
	check(bar.flow_panel.visible and not FlowMode.state().enabled, "click opens the settings")
	bar.flow_panel.master_switch.button_pressed = true
	check(FlowMode.state().enabled and bar.flow_button.text == "Flow: On", "the settings' switch turns it on")
	bar.flow_panel.close()
	FlowMode.state().set_button_visible(false)
	check(not bar.flow_button.visible, "hideable")
	FlowMode.reset()
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame
