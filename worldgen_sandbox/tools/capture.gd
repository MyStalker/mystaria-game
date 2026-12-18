extends SceneTree
## Drives the real window through its own controls and saves screenshots to out/.
##   godot --path . -s res://tools/capture.gd

const Proofs := preload("res://gen/proof_layouts.gd")
var main: Control
var bad := 0


func _init() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames(3)
	root.get_texture().get_image().save_png("res://out/%s.png" % name)
	print("%s: %s" % [name, main.status.text])


func expect(value: bool, what: String) -> void:
	if not value:
		bad += 1
		print("FAIL ", what)


func go(to: Vector3i) -> void:
	var p: Dictionary = main.Nav.path(main.world, main.view.actor, to, main.rules)
	expect(p.ok, "route to %s" % to)
	for s in p.steps.slice(1):
		var d := Vector2i(s.cell.x - main.view.actor.x, s.cell.y - main.view.actor.y).sign()
		main.walk(d, s.kind == &"jump")
		expect(main.view.actor == s.cell, "step to %s" % s.cell)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://out")
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.open(0, "1")
	await shot("cave-seed1")
	main.open(0, "2")
	await shot("cave-seed2")

	main.open(2)
	go(Vector3i(2, 4, 1))
	main.shoot(Vector2i(5, 4))
	expect(main.view.shot_hit, "street shot hits")
	main.level_slider.value = 1
	await shot("town-street")
	go(Vector3i(8, 4, 3))
	main.shoot(Vector2i(5, 4))
	expect(main.status.text.contains("balcony dummy"), "balcony shot hits the balcony dummy")
	main.level_slider.value = 0
	await shot("town-balcony")

	main.open(1)
	for i in 3:
		main.pour()
	for i in 400:
		await process_frame
	await shot("proof-cave-water")
	go(main.map.exit)
	expect(main.view.actor == main.map.exit, "walked stairs and jump to the exit")

	# Undermine the east ledge from the gap, then let the roof go.
	main.open(1)
	go(Vector3i(6, 2, 1))
	for x in range(7, 12):
		while main.world.is_solid(Vector3i(x, 2, 1)):
			main.strike(Vector2i(x, 2), 0)
		if x < 11:
			go(Vector3i(x, 2, 1))
	expect(not main.structure.pending.is_empty(), "warning started")
	main.level_slider.value = 1
	await shot("collapse-warning")
	main.level_slider.value = 0
	go(Vector3i(6, 2, 1))
	while not main.structure.pending.is_empty():
		await process_frame
	expect(not main.view.lowered.is_empty(), "ground above sank")
	main.recheck()
	expect(not main.view.findings.any(func(f: Dictionary) -> bool: return f.code == &"unreachable_exit"), "exit marker sank with the ground")
	await shot("collapse-after")

	# Real input events, through the window.
	main.open(1)
	await frames(3)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_A
	key.pressed = true
	Input.parse_input_event(key)
	await frames(8)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	expect(main.view.actor == Vector3i(1, 6, 2), "holding A walks west to the wall")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = main.view.global_position + main.view.centre(Vector3i(1, 5, 2))
	click.global_position = click.position
	root.push_input(click, true)
	await frames(2)
	expect(main.status.text.contains("nothing to mine on this level"), "clicking open floor mines nothing: " + main.status.text)

	main.open(0, "20")
	main.batch_count.value = 10
	main.start_batch()
	while not main._batch.is_empty():
		await process_frame
	expect(main.batch_list.get_item_text(0) == "10 seeds checked, 0 flagged", "batch button: " + main.batch_list.get_item_text(0))
	await shot("batch")
	print("capture: %d problems" % bad)
	quit(1 if bad > 0 else 0)
