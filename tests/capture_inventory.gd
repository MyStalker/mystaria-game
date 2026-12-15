extends Node
## Screenshots of the pack window (pack and character pages), a drag in progress with its drop
## highlight and load preview, the XP feed and the HUD load bar. Needs a display (xvfb-run).
##   godot --path . --resolution 1920x1080 res://tests/capture_inventory.tscn -- --out=/tmp/inv
## Saves <out>_pack.png, _tooltip.png (rich item tooltip, tool filter on, hands lit for the
## hovered pickaxe), _drag.png, _heavy.png, _hero.png (Hero page, health breakdown),
## _hero_attack.png (attack bonus breakdown), _professions.png (blacksmithing tiers and records),
## _professions_mining.png and _feed.png. Add --resolution 1280x720 for the small layout.

var out := "user://inv"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	main.start_expedition(12345)
	await _frames(10)
	var world: World = main.world
	var ctx := world.context
	var inv := ctx.inventory
	inv.add(Defs.item(&"iron_ore"), 34)
	inv.add(Defs.item(&"coal"), 18)
	inv.add(Defs.item(&"trufula_root"), 6)
	CraftItems.add(inv, &"boughsteel_pickaxe", 1, CraftGrade.A)
	inv.move_stack_to(inv.shimmer, 0)
	# Stow the prospector so the pack shows a stowed tool.
	InventoryFeature.stow_belt_tool(ctx.tools, 1, inv)
	MiningFeature.persistent_xp = 160
	HeroSheet.get_persistent().progression.xp = 31
	var window := ctx.hud.inventory_window
	window.visible = true
	await _frames(10)
	await _shot("pack")

	# The rich tooltip of the graded pickaxe (compared with the basic pickaxe in hand), with the
	# tool filter on and the hands lit as compatible. The tooltip is placed as Godot would show it.
	var pick: UiItemSlot = null
	for b in window.pack_buttons:
		if (b as UiItemSlot).grade != &"":
			pick = b
	window.filter_bar.set_active(&"tool", true)
	window._hovered = pick
	var tip_panel := PanelContainer.new()
	tip_panel.theme = UiTheme.build()
	tip_panel.theme_type_variation = &"TooltipPanel"
	tip_panel.add_child(UiItemTooltip.build(pick.inspect.call()))
	ctx.hud.add_child(tip_panel)
	await _frames(2)
	var r := pick.get_global_rect()
	tip_panel.global_position = Vector2(minf(r.end.x + 8.0, 1920.0 - tip_panel.size.x - 8.0), r.position.y)
	await _frames(6)
	await _shot("tooltip")
	tip_panel.queue_free()
	window._hovered = null
	window.filter_bar.clear()
	await _frames(4)

	# A drag in progress: the iron ore stack held over the first Shimmer... over an empty pack slot.
	var src := window.pack_buttons[1] as UiItemSlot
	for i in window.pack_buttons.size():
		var s := window.pack_buttons[i] as UiItemSlot
		if s.item == Defs.item(&"iron_ore"):
			src = s
			break
	var data: ItemDragData = src.drag_provider.call()
	src.force_drag(data, src.make_drag_ghost())
	src.dragging_from = true
	var target := window.shimmer_buttons[2] as UiItemSlot
	var to_window := get_tree().root.get_final_transform()
	var pos: Vector2 = to_window * (target.get_global_rect().get_center() + Vector2(6, 4))
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	await _frames(6)
	Input.parse_input_event(ev)
	await _frames(6)
	await _shot("drag")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)
	await _frames(6)

	# Heavy: lots of adamantite pushes the load into the overloaded tier.
	inv.add(Defs.item(&"tungsten_ore"), 220)
	# A weaker hero (only for this shot) so the same load reads as overloaded.
	var strength := HeroSheet.get_persistent().str_attr
	HeroSheet.get_persistent().str_attr = 3.0
	ctx.carry_load.refresh_capacity()
	var away: Vector2 = to_window * Vector2(1900, 1000)
	ev.position = away
	ev.global_position = away
	Input.parse_input_event(ev)
	await _frames(10)
	await _shot("heavy")

	HeroSheet.get_persistent().str_attr = strength
	ctx.carry_load.refresh_capacity()
	window.show_page(1)
	await _frames(10)
	await _shot("hero")
	window.hero_page.select(&"attack")
	await _frames(6)
	await _shot("hero_attack")

	# Professions: a few blacksmithing steps passed by hand at different grades.
	var rules := CraftRules.load_default()
	var catalog := CraftCatalog.load_default()
	var progress := CraftingFeature.progress()
	for done: Array in [[&"boughsteel_billets", &"smelt", CraftGrade.A], [&"boughsteel_billets", &"cast", CraftGrade.S],
			[&"boughsteel_pickaxe", &"forge", CraftGrade.B], [&"boughsteel_pickaxe", &"quench", CraftGrade.C],
			[&"boughsteel_tongs", &"forge", CraftGrade.S]]:
		var recipe := catalog.recipe(done[0])
		progress.award_manual(rules, catalog, recipe, recipe.step(done[1]), done[2])
	window.show_page(2)
	window.professions_page.select(&"blacksmithing")
	await _frames(10)
	await _shot("professions")
	window.professions_page.select(&"mining")
	await _frames(6)
	await _shot("professions_mining")
	window.visible = false

	# XP feed: a mining gain and a combat gain.
	MiningFeature.persistent_xp += 12
	HeroSheet.get_persistent().progression.xp += 8
	await _frames(30)
	await _shot("feed")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, tag])
	print("saved ", "%s_%s.png" % [out, tag])
