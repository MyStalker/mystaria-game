extends Control
## Plays one crafting minigame on its own, for trying it by hand: no inventory, no records,
## nothing consumed. Run from the project folder:
##
##   godot --path . res://features/crafting/bench/minigame_bench.tscn -- --operation=smelt
##
## Optional: --recipe=boughsteel_pickaxe --step=forge (instead of --operation), --kit=c|b|a|s,
## --tier=low|high, --speed=0.5. In the editor: open this scene and press F6; with no
## arguments it plays the first step that uses a registered minigame (or the stand-in).
## The buttons along the top switch kit, station tier and speed and restart the step.

var recipe_id: StringName = &""
var step_id: StringName = &""
var kit_grade: int = CraftGrade.C
var tier_id: StringName = &"a"
var speed: float = 1.0

var _stage: Control
var _status: Label
var _game: CraftMinigame
var _rules: CraftRules
var _catalog: CraftCatalog


func _ready() -> void:
	_rules = CraftRules.load_default()
	_catalog = CraftCatalog.load_default()
	var operation: StringName = &""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--operation="):
			operation = StringName(arg.trim_prefix("--operation="))
		elif arg.begins_with("--recipe="):
			recipe_id = StringName(arg.trim_prefix("--recipe="))
		elif arg.begins_with("--step="):
			step_id = StringName(arg.trim_prefix("--step="))
		elif arg.begins_with("--kit="):
			kit_grade = maxi(CraftGrade.from_letter(arg.trim_prefix("--kit=")), CraftGrade.C)
		elif arg.begins_with("--tier="):
			tier_id = StringName(arg.trim_prefix("--tier="))
		elif arg.begins_with("--speed="):
			speed = arg.trim_prefix("--speed=").to_float()
	_pick_step(operation)
	_build()
	restart()


## Finds the recipe step to play: the one named, else the first step of `operation`, else the
## first step with a real minigame, else the very first step.
func _pick_step(operation: StringName) -> void:
	if recipe_id != &"" and step_id != &"":
		return
	var fallback: Array = []
	for r in _catalog.recipe_list():
		if recipe_id != &"" and r.id != recipe_id:
			continue
		for s in r.steps:
			if s.automatic:
				continue
			if fallback.is_empty():
				fallback = [r.id, s.id]
			if (operation != &"" and s.operation == operation) or (operation == &"" and CraftMinigames.has_real(s.operation)):
				recipe_id = r.id
				step_id = s.id
				return
	recipe_id = fallback[0]
	step_id = fallback[1]


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.065, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.offset_top = 44
	add_child(_stage)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 8
	bar.offset_top = 6
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	_add_button(bar, "Kit: next grade", func() -> void:
		kit_grade = CraftGrade.C if kit_grade >= CraftGrade.S else kit_grade + 1
		restart())
	_add_button(bar, "Forge: next tier", func() -> void:
		var ids: Array[StringName] = []
		for t in CraftRules.load_default().stations.tiers:
			ids.append(t.id)
		tier_id = ids[(maxi(ids.find(CraftRules.load_default().stations.resolve_id(tier_id)), 0) + 1) % ids.size()]
		restart())
	_add_button(bar, "Speed: next", func() -> void:
		var options := _rules.speed.speed_options
		speed = options[(options.find(speed) + 1) % options.size()]
		restart())
	_add_button(bar, "Restart", restart)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	bar.add_child(_status)


func _add_button(bar: HBoxContainer, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	bar.add_child(b)


func restart() -> void:
	if _game != null:
		_game.queue_free()
	var ctx := CraftBench.context(recipe_id, step_id, {"kit_grade": kit_grade, "station_tier": tier_id, "speed": speed})
	var def := CraftMinigames.find(ctx.operation)
	_game = def.scene.instantiate()
	_stage.add_child(_game)
	_game.finished.connect(_on_finished.bind(ctx))
	_game.begin(ctx)
	_status.text = "%s / %s  |  %s  |  kit %s, stations %s, speed %d%%" % [recipe_id, step_id, def.display_name, CraftGrade.letter(kit_grade), tier_id, roundi(speed * 100.0)]


func _on_finished(result: CraftMinigameResult, ctx: CraftMinigameContext) -> void:
	var verdict := CraftBench.judge(ctx.rules, result)
	var text := "Result: grade %s, score %d (speed %d%%, precision %d%%), %.1f s, stamina %.1f, mana %.1f" % [
		CraftGrade.letter(verdict.grade), roundi(verdict.score), roundi(result.speed_score * 100.0),
		roundi(result.precision_score * 100.0), result.seconds, result.stamina_spent, result.mana_spent]
	if result.failed:
		text = "Result: F (%s) %s" % [result.fail_reason, result.fail_text]
	print(text)
	_status.text = text + "   Press Restart to play again."
