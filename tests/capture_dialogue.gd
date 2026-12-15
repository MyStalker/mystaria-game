extends Node
## Screenshots of the dialogue panel (N01). Needs a display (xvfb-run).
##   godot --path . --rendering-driver opengl3 res://tests/capture_dialogue.tscn -- --out=/tmp/dlg [--size=1920x1080]
## Saves:
##   <out>_conversation.png  two-portrait composition, right speaker active (draft sample copy)
##   <out>_left_speaker.png  the left speaker active, the listener dimmed with their last expression
##   <out>_choices.png       the draft sample's choices with Plenty Day on (plain, yellow !, violet)
##   <out>_styles.png        every highlight: plain, offer !, turn-in ?, temporary, quest + temporary
##   <out>_tails.png         panel alone at three sizes with no tail, the left tail and the up tail,
##                           on dark and light grounds (nine-slice and fringe check)

var out := "user://dlg"
var _bg: ColorRect


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(root)
	add_child(root)
	_bg = ColorRect.new()
	_bg.color = Color("2f3a33")
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_bg)
	var note := Label.new()
	note.text = "Capture backdrop (stands in for the game world)"
	note.theme_type_variation = &"DenseLabel"
	note.position = Vector2(24, 16)
	root.add_child(note)

	var view := DialogueView.new()
	root.add_child(view)
	var sample := DialogueLibrary.get_def(&"sample_intro_draft")
	var r := DialogueRunner.new(sample, { "plenty_day": true })
	view.open(r)
	await _frames(6)
	await _shot("conversation")
	# Through to Vespera's question (Rascal speaking).
	r.advance()
	await _frames(2)
	await _shot("choices")
	r.choose(2)
	r.advance()
	r.advance()
	await _frames(4)
	await _shot("left_speaker")
	view.close()

	var styles := DialogueRunner.new(_styles_def())
	view.open(styles)
	styles.advance()
	await _frames(6)
	await _shot("styles")
	view.close()
	view.visible = false

	_bg.color = UiTokens.MIST
	var grid := Control.new()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(grid)
	var dark := ColorRect.new()
	dark.color = UiTokens.NIGHT
	dark.position = Vector2(0, 0)
	dark.size = Vector2(960, 1080)
	grid.add_child(dark)
	# Approved 12 px tail overlap beside the proposed 40 px, on dark and light grounds, at
	# several panel sizes (nine-slice check).
	var ov := float(UiTokens.DIALOGUE_TAIL_OVERLAP)
	var ov2 := float(UiTokens.DIALOGUE_TAIL_OVERLAP_PROPOSED)
	var specs := [
		[Vector2(150, 90), Vector2(640, 380), UiDialoguePanel.Tail.LEFT, 0.5, ov, "Left tail, approved 12 px overlap, 640x380"],
		[Vector2(150, 560), Vector2(720, 300), UiDialoguePanel.Tail.LEFT, 0.3, ov2, "Left tail, PROPOSED 40 px overlap, 720x300"],
		[Vector2(1110, 120), Vector2(680, 330), UiDialoguePanel.Tail.UP, 0.2, ov, "Up tail at 20 %, approved 12 px, 680x330"],
		[Vector2(1040, 600), Vector2(820, 260), UiDialoguePanel.Tail.UP, 0.7, ov2, "Up tail at 70 %, PROPOSED 40 px, 820x260"],
	]
	var panels: Array[UiDialoguePanel] = []
	for s in specs:
		var p := UiDialoguePanel.new()
		grid.add_child(p)
		p.position = s[0]
		p.tail = s[2]
		p.tail_offset = s[3]
		p.tail_overlap = s[4]
		p.set_speaker("Speaker", &"left")
		var l := Label.new()
		l.text = s[5]
		l.add_theme_font_size_override("font_size", UiTokens.FONT_DIALOGUE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.body.add_child(l)
		panels.append(p)
	# Wrapped labels report their real height only once they have a width: size twice.
	for pass_i in 2:
		for i in panels.size():
			panels[i].size = specs[i][1]
		await _frames(3)
	await _shot("tails")
	get_tree().quit()


## Every choice highlight in one list (capture only; mirrors the approved rules).
func _styles_def() -> DialogueDef:
	return DialogueDef.from_dict({
		"id": "capture_styles", "status": "draft",
		"speakers": {
			"rascal": { "name": "Rascal", "side": "left" },
			"vespera": { "name": "Dame Vespera", "portrait": "vespera", "side": "right" },
		},
		"start": "s",
		"nodes": { "s": {
			"lines": [{ "speaker": "vespera", "text": "Choice highlights: plain, quest offer, quest turn-in, temporary, and quest over temporary." }],
			"choices": [
				{ "id": "a", "text": "Plain choice (ivory, no symbol)" },
				{ "id": "b", "text": "Quest offer: yellow with !", "kind": "quest_offer" },
				{ "id": "c", "text": "Quest turn-in: yellow with ?", "kind": "quest_turn_in" },
				{ "id": "d", "text": "Temporary: violet with its mark until chosen once", "temporary": true },
				{ "id": "e", "text": "Quest offer that is also temporary: yellow wins, both symbols stay", "kind": "quest_offer", "temporary": true },
			],
		} },
	})


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, tag])
	print("saved ", "%s_%s.png" % [out, tag])
