extends Control
## Sandbox window: seed field, regenerate, overhead map, a test body, and the map checker.

const W := preload("res://sim/voxel_world.gd")
const Rules := preload("res://sim/move_rules.gd")
const Nav := preload("res://sim/nav.gd")
const Shots := preload("res://sim/projectiles.gd")
const Mining := preload("res://sim/mining.gd")
const Structure := preload("res://sim/structure.gd")
const Water := preload("res://sim/water.gd")
const Generator := preload("res://gen/world_generator.gd")
const Proofs := preload("res://gen/proof_layouts.gd")
const Validator := preload("res://check/validator.gd")
const MapView := preload("res://view/map_view.gd")

const STEP_SECONDS := 0.11
const WATER_SECONDS := 0.06
const KEYS := {KEY_D: Vector2i(1, 0), KEY_S: Vector2i(0, 1), KEY_A: Vector2i(-1, 0), KEY_W: Vector2i(0, -1)}

var map := {}
var world: W
var structure: Structure
var mining: Mining
var rules := Rules.player()

var view := MapView.new()
var seed_edit := LineEdit.new()
var layout_pick := OptionButton.new()
var level_slider := HSlider.new()
var level_label := Label.new()
var report := RichTextLabel.new()
var status := Label.new()
var batch_list := ItemList.new()
var batch_button := Button.new()
var batch_count := SpinBox.new()

var _move_wait := 0.0
var _water_wait := 0.0
var _batch := {}


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.set_anchors_preset(PRESET_FULL_RECT)
	add_child(row)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 350
	row.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	pad.add_child(col)

	for text in ["Generated cave", "Proof: cave (stairs, jump, basin)", "Proof: town (balcony)"]:
		layout_pick.add_item(text)
	layout_pick.item_selected.connect(func(_i: int) -> void: regenerate())
	col.add_child(layout_pick)

	var seed_row := HBoxContainer.new()
	seed_row.add_child(_text("Seed"))
	seed_edit.text = "1"
	seed_edit.size_flags_horizontal = SIZE_EXPAND_FILL
	seed_edit.tooltip_text = "A number, or any word"
	seed_edit.text_submitted.connect(func(_t: String) -> void: regenerate())
	seed_row.add_child(seed_edit)
	seed_row.add_child(_button("Random", func() -> void:
		seed_edit.text = str(randi_range(1, 999999))
		regenerate()))
	col.add_child(seed_row)
	col.add_child(_button("Regenerate", regenerate))

	col.add_child(HSeparator.new())
	col.add_child(level_label)
	level_slider.focus_mode = FOCUS_NONE
	level_slider.step = 1
	level_slider.value_changed.connect(func(_v: float) -> void: _level_changed())
	col.add_child(level_slider)
	col.add_child(_text("Wall draw height (looks only)"))
	var wall := HSlider.new()
	wall.focus_mode = FOCUS_NONE
	wall.max_value = 2.5
	wall.step = 0.1
	wall.value = 1.0
	wall.value_changed.connect(func(v: float) -> void:
		view.walls.scale = v
		view.queue_redraw())
	col.add_child(wall)
	var toggles := HBoxContainer.new()
	for t in [["Routes", "show_routes"], ["Names", "show_labels"], ["Cave-in risk", "show_risk"]]:
		var box := CheckBox.new()
		box.text = t[0]
		box.button_pressed = true
		box.focus_mode = FOCUS_NONE
		box.toggled.connect(func(on: bool) -> void:
			view.set(t[1], on)
			view.queue_redraw())
		toggles.add_child(box)
	col.add_child(toggles)

	col.add_child(HSeparator.new())
	var tools := HBoxContainer.new()
	tools.add_child(_button("Pour water", pour))
	tools.add_child(_button("Back to start", func() -> void:
		view.actor = map.start
		view.queue_redraw()))
	tools.add_child(_button("Re-check", recheck))
	col.add_child(tools)
	var help := _text("WASD walk   Space jump ahead\nLeft click mine (Shift: ceiling, Ctrl: floor)\nRight click shoot on your level\nC support on/off at the cursor\nCyan corner: another floor underneath\nHollow dot: body on a hidden floor")
	help.add_theme_font_size_override("font_size", 13)
	col.add_child(help)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 46
	status.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	col.add_child(status)

	col.add_child(HSeparator.new())
	report.bbcode_enabled = true
	report.size_flags_vertical = SIZE_EXPAND_FILL
	report.focus_mode = FOCUS_NONE
	col.add_child(report)
	var batch_row := HBoxContainer.new()
	batch_count.min_value = 10
	batch_count.max_value = 500
	batch_count.value = 50
	batch_count.step = 10
	batch_row.add_child(batch_count)
	batch_button.text = "Check seeds from here"
	batch_button.focus_mode = FOCUS_NONE
	batch_button.pressed.connect(start_batch)
	batch_row.add_child(batch_button)
	col.add_child(batch_row)
	batch_list.custom_minimum_size.y = 90
	batch_list.focus_mode = FOCUS_NONE
	batch_list.item_selected.connect(func(i: int) -> void:
		var s = batch_list.get_item_metadata(i)
		if s != null:
			open(0, str(s)))
	col.add_child(batch_list)

	view.size_flags_horizontal = SIZE_EXPAND_FILL
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.clip_contents = true
	view.tile_pressed.connect(_tile_pressed)
	view.resized.connect(view.queue_redraw)
	row.add_child(view)
	regenerate()


func _text(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l


func _button(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(action)
	return b


func open(layout: int, p_seed: String = "1") -> void:
	layout_pick.select(layout)
	seed_edit.text = p_seed
	regenerate()


func seed_value() -> int:
	var t := seed_edit.text.strip_edges()
	return t.to_int() if t.is_valid_int() else absi(hash(t))


func regenerate() -> void:
	seed_edit.release_focus()
	var made: Dictionary
	match layout_pick.selected:
		1: made = Proofs.cave()
		2: made = Proofs.town()
		_: made = Generator.generate(seed_value())
	if made.is_empty():
		status.text = "No layout found for this seed."
		return
	map = made
	world = map.world
	structure = Structure.new(world)
	mining = Mining.new(world, structure)
	view.map = map
	view.structure = structure
	view.actor = map.start
	view.shot = []
	view.lowered = {}
	status.text = ""
	level_slider.max_value = world.size.z - 2
	level_slider.value = 0
	_level_changed()
	recheck()


func recheck() -> void:
	var r := Validator.check(map, rules)
	view.findings = r.findings
	var s: Dictionary = r.stats
	var t := "[b]%s[/b]\n" % ("[color=#7be08a]Map OK[/color]" if r.ok else "[color=#ff6a5a]%d problem%s[/color]" % [r.findings.size(), "" if r.findings.size() == 1 else "s"])
	for f in r.findings.slice(0, 12):
		t += "[color=#ff9a8a]%s[/color] %s %s\n" % [f.code, f.cell, f.detail]
	if map.kind == "cave":
		var n := {&"main": 0, &"loop": 0, &"branch": 0}
		for c in map.corridors:
			n[c.kind] += 1
		t += "Seed %d\n[color=#ffcc40]Main route: %d rooms[/color]\n[color=#59e6bf]Loops: %d[/color]   [color=#d980f2]Branches: %d[/color]\n" % [map.seed, map.main.size(), n[&"loop"], n[&"branch"]]
	if s.has("route_steps"):
		t += "Start to exit: %d steps%s\n" % [s.route_steps, ", needs a jump" if s.exit_needs_jump else ", no jump needed"]
	t += "Tiles with stacked floors: %d" % s.stacked_columns
	report.text = t
	view.queue_redraw()


func _level_changed() -> void:
	view.view_level = int(level_slider.value)
	level_label.text = "Level shown: %s" % ("all (overview)" if view.view_level == 0 else str(view.view_level))
	view.queue_redraw()


func pour() -> void:
	var at: Vector3i = map.spring if map.spring.x >= 0 else view.actor
	world.water[world.idx(at)] += 10
	status.text = "Poured 10 units at level %d." % at.z
	view.queue_redraw()


func _process(dt: float) -> void:
	_water_wait -= dt
	if _water_wait <= 0.0:
		_water_wait = WATER_SECONDS
		if Water.step(world) > 0:
			view.queue_redraw()
	if not structure.pending.is_empty():
		_report_collapse(structure.tick(dt))
	_poll_batch()
	_move_wait -= dt
	if _move_wait > 0.0 or get_viewport().gui_get_focus_owner() != null:
		return
	for key: Key in KEYS:
		if Input.is_physical_key_pressed(key):
			walk(KEYS[key], false)
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_SPACE:
		walk(view.facing, true)
	elif event.physical_keycode == KEY_C:
		toggle_support(view.hover)


func walk(d: Vector2i, jumping: bool) -> void:
	view.facing = d
	for e in Nav.edges(world, view.actor, rules):
		var to: Vector3i = e[0]
		if Vector2i(to.x - view.actor.x, to.y - view.actor.y).sign() == d and (e[1] == &"jump") == jumping:
			view.actor = to
			_move_wait = STEP_SECONDS
			status.text = "Level %d (%s)" % [to.z, e[1]]
			break
	view.queue_redraw()


func _tile_pressed(tile: Vector2i, button: int, mods: int) -> void:
	get_viewport().gui_release_focus()
	if button == MOUSE_BUTTON_LEFT:
		strike(tile, mods)
	elif button == MOUSE_BUTTON_RIGHT:
		shoot(tile)


func strike(tile: Vector2i, dz: int) -> void:
	var r := mining.strike(view.actor, tile, dz)
	view.lowered = {}
	if not r.ok:
		status.text = "Level %d: %s." % [r.cell.z, r.reason]
	else:
		status.text = "Mined level %d.%s" % [r.cell.z, " It broke." if r.broke else ""]
		_report_collapse(r.events)
		if r.broke and not structure.pending.is_empty():
			status.text += " The roof is giving way! 3 seconds."
	view.actor = world.settle_body(view.actor)
	view.queue_redraw()


func shoot(tile: Vector2i) -> void:
	var r := Shots.fire_level(world, view.actor, Vector2(tile) + Vector2(0.5, 0.5), 20.0, map.targets)
	view.shot = r.cells
	view.shot_hit = r.hit == &"target"
	status.text = "Shot on level %d hit %s." % [view.actor.z, r.id if r.hit == &"target" else ("a wall" if r.hit == &"wall" else "nothing")]
	view.queue_redraw()


func toggle_support(tile: Vector2i) -> void:
	var c := Vector3i(tile.x, tile.y, view.actor.z)
	if not world.in_bounds(c) or Vector2(tile - Vector2i(view.actor.x, view.actor.y)).length() > 2.0:
		status.text = "Too far away for a support."
	elif world.get_v(c) == W.PROP:
		status.text = "Support removed."
		_report_collapse(structure.remove_support(c))
	else:
		status.text = "Support placed." if structure.place_support(c) else "No room for a support there."
	view.queue_redraw()


func _report_collapse(events: Array) -> void:
	if events.is_empty():
		if not structure.pending.is_empty():
			view.queue_redraw()
		return
	for ev in events:
		if ev.kind == &"floating":
			status.text = "%d floating blocks fell at once." % ev.blocks
		elif ev.lowered.is_empty():
			status.text = "Cave-in: the hole filled with rubble."
		else:
			status.text = "Cave-in: the ground above sank on %d tiles." % ev.lowered.size()
		view.lowered.merge(ev.lowered, true)
	view.actor = world.settle_body(view.actor)
	var moved := {}
	for c: Vector3i in map.targets:
		moved[world.settle_body(c)] = map.targets[c]
	map.targets = moved
	map.start = world.settle_body(map.start)
	map.exit = world.settle_body(map.exit)
	for r in map.rooms:
		r.anchor = world.settle_body(r.anchor)
	view.queue_redraw()


# --- Batch of seeds on worker threads --------------------------------------------------------

func start_batch() -> void:
	if not _batch.is_empty():
		return
	var n := int(batch_count.value)
	var from := seed_value()
	var results := []
	results.resize(n)
	batch_list.clear()
	var work := func(i: int) -> void:
		var m := Generator.generate(from + i)
		results[i] = ["no_layout"] if m.is_empty() else Validator.check(m).findings.map(func(f: Dictionary) -> String: return f.code)
	_batch = {"from": from, "n": n, "results": results}
	_batch["id"] = WorkerThreadPool.add_group_task(work, n, 4)
	batch_button.disabled = true


func _poll_batch() -> void:
	if _batch.is_empty():
		return
	if not WorkerThreadPool.is_group_task_completed(_batch.id):
		batch_button.text = "%d / %d" % [WorkerThreadPool.get_group_processed_element_count(_batch.id), _batch.n]
		return
	WorkerThreadPool.wait_for_group_task_completion(_batch.id)
	var flagged := 0
	for i in _batch.n:
		if not _batch.results[i].is_empty():
			flagged += 1
			batch_list.add_item("Seed %d: %s" % [_batch.from + i, ", ".join(_batch.results[i])])
			batch_list.set_item_metadata(batch_list.item_count - 1, _batch.from + i)
	batch_list.add_item("%d seeds checked, %d flagged" % [_batch.n, flagged])
	batch_list.move_item(batch_list.item_count - 1, 0)
	batch_button.text = "Check seeds from here"
	batch_button.disabled = false
	_batch = {}


func _exit_tree() -> void:
	if not _batch.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(_batch.id)
