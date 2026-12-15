extends TestCase
## Dialogue data, runner and panel (N01): the JSON format and its validation, the shipped
## conversations, walking lines and choices, the approved highlight rules (yellow quest with
## ! or ?, violet temporary until chosen once, yellow wins and keeps both symbols), the panel's
## approved assembly positions, and the two-portrait view.

const SAMPLE := """{
	"id": "t", "status": "draft",
	"speakers": {
		"a": { "name": "Ann", "portrait": "ann", "side": "left" },
		"b": { "name": "Bo", "side": "right" }
	},
	"start": "one",
	"nodes": {
		"one": {
			"lines": [
				{ "speaker": "b", "expression": "smirk", "text": "Hello, {who}." },
				{ "speaker": "a", "text": "Hi." }
			],
			"choices": [
				{ "id": "plain", "text": "Plain", "next": "two" },
				{ "id": "offer", "text": "Offer", "kind": "quest_offer", "event": "took", "next": "two" },
				{ "id": "temp", "text": "Temp", "temporary": true, "next": "one" },
				{ "id": "both", "text": "Both", "kind": "quest_turn_in", "temporary": true, "next": "end" },
				{ "id": "gated", "text": "Gated", "requires": "open", "next": "end" },
				{ "id": "not_gated", "text": "Not", "requires": "!open", "next": "end" }
			]
		},
		"two": { "lines": [ { "speaker": "b", "text": "Bye {who}." } ], "next": "empty" },
		"empty": { "next": "end", "lines": [ { "speaker": "a", "text": "..." } ] }
	}
}"""


func _def() -> DialogueDef:
	return DialogueLibrary.parse(SAMPLE)


func test_format_parses_with_defaults() -> void:
	var d := _def()
	check(d != null, "sample parses")
	check_eq(d.validate(), PackedStringArray(), "sample is valid")
	check_eq(d.speaker(&"b").portrait, "b", "portrait defaults to the speaker id")
	check_eq(d.speaker(&"a").side, &"left", "side kept")
	var l: Dictionary = d.node(&"one").lines[1]
	check_eq(l.expression, &"neutral", "expression defaults to neutral")
	var c: Dictionary = d.node(&"one").choices[0]
	check_eq(c.kind, &"", "plain choice kind")
	check(not c.temporary, "not temporary by default")
	check_eq(d.node(&"two").next, &"empty", "next kept")


func test_validation_reports_mistakes() -> void:
	var bad := DialogueLibrary.parse("""{
		"id": "bad", "status": "maybe",
		"speakers": { "a": { "side": "middle" } },
		"start": "nope",
		"nodes": {
			"n": {
				"lines": [ { "speaker": "ghost", "text": "Boo" }, "loose string" ],
				"choices": [ { "id": "x", "text": "Go", "next": "missing", "kind": "weird" }, { "id": "x", "text": "" } ]
			},
			"empty": {}
		}
	}""")
	var errs := "\n".join(bad.validate())
	for part in ["status 'maybe'", "side must be left or right", "start node 'nope'", "unknown speaker 'ghost'",
			"must be an object", "missing node 'missing'", "unknown kind 'weird'", "duplicate choice id 'x'",
			"has no text", "'empty' is empty"]:
		check(errs.contains(part), "reports: %s (got: %s)" % [part, errs])
	check(DialogueLibrary.parse("[1, 2]") == null, "a JSON array is not a conversation")


func test_shipped_dialogue_files_are_valid() -> void:
	DialogueLibrary.reload()
	check(DialogueLibrary.errors().is_empty(), "no errors in data/dialogue (%s)" % str(DialogueLibrary.errors()))
	for id in [&"vespera_bounty", &"sample_intro_draft"]:
		check(DialogueLibrary.has_def(id), "%s registered" % id)
	check_eq(DialogueLibrary.get_def(&"sample_intro_draft").status, &"draft", "draft sample marked draft")


func test_runner_walks_lines_then_choices() -> void:
	var r := DialogueRunner.new(_def(), {}, { "who": "Rascal" })
	var shown: Array = []
	r.line_shown.connect(func(l: Dictionary) -> void: shown.append(l.text))
	var events: Array = []
	r.choice_selected.connect(func(c: Dictionary) -> void: events.append(c.event))
	var done := [false]
	r.finished.connect(func() -> void: done[0] = true)
	r.start()
	check_eq(shown, ["Hello, Rascal."], "first line, vars filled")
	var line := r.current_line()
	check_eq(line.name, "Bo", "speaker name")
	check_eq(line.side, &"right", "speaker side")
	check_eq(line.expression, &"smirk", "expression")
	check(not r.awaiting_choice(), "a line is showing")
	r.choose(0)
	check_eq(shown.size(), 1, "choose is ignored while a line shows")
	r.advance()
	r.advance()
	check(r.awaiting_choice(), "choices after the last line")
	var labels := r.current_choices().map(func(c: Dictionary) -> String: return c.text)
	check_eq(labels, ["Plain", "Offer", "Temp", "Both", "Not"], "gated choice hidden, negated one offered")
	r.flags["open"] = true
	r.start()
	r.advance()
	r.advance()
	labels = r.current_choices().map(func(c: Dictionary) -> String: return c.text)
	check(labels.has("Gated") and not labels.has("Not"), "flags decide which choices are offered")
	r.choose(1)
	check_eq(events, [&"took"], "the choice's event goes out")
	check_eq(r.node_id, &"two", "went to the chosen node")
	check_eq(shown[shown.size() - 1], "Bye Rascal.", "next node's line")
	r.advance()
	check_eq(r.node_id, &"empty", "followed next")
	r.advance()
	check(done[0] and not r.is_running(), "finished at end")


func test_highlight_rules() -> void:
	# Approved: quest options yellow with ! or ?; temporary violet until first chosen; yellow wins
	# over violet and the symbols stay.
	check_eq(DialogueRunner.highlight_of(&"", false), DialogueRunner.HIGHLIGHT_NONE, "plain")
	check_eq(DialogueRunner.highlight_of(&"quest_offer", false), DialogueRunner.HIGHLIGHT_QUEST, "offer is yellow")
	check_eq(DialogueRunner.highlight_of(&"", true), DialogueRunner.HIGHLIGHT_TEMPORARY, "temporary is violet")
	check_eq(DialogueRunner.highlight_of(&"quest_turn_in", true), DialogueRunner.HIGHLIGHT_QUEST, "yellow wins")
	check_eq(DialogueRunner.symbols_of(&"quest_offer", false), [&"quest_offer"] as Array[StringName], "offer !")
	check_eq(DialogueRunner.symbols_of(&"quest_turn_in", true), [&"quest_turn_in", &"temporary"] as Array[StringName],
		"yellow keeps the quest symbol and the temporary mark")
	check_eq(DialogueRunner.symbols_of(&"", false), [] as Array[StringName], "plain has no symbol")

	var seen := {}
	var r := DialogueRunner.new(_def(), {}, {}, seen)
	r.start()
	r.advance()
	r.advance()
	var by_id := {}
	for c in r.current_choices():
		by_id[c.id] = c
	check_eq(by_id[&"temp"].highlight, DialogueRunner.HIGHLIGHT_TEMPORARY, "new temporary choice is violet")
	check_eq(by_id[&"both"].highlight, DialogueRunner.HIGHLIGHT_QUEST, "quest + temporary is yellow")
	r.choose(2)  # "Temp" leads back to the same node.
	check(seen.has("t/one/temp"), "chosen temporary choice remembered in the owner's dictionary")
	r.advance()
	r.advance()
	for c in r.current_choices():
		by_id[c.id] = c
	check_eq(by_id[&"temp"].highlight, DialogueRunner.HIGHLIGHT_NONE, "violet clears after the first choice")
	check_eq(by_id[&"temp"].symbols, [] as Array[StringName], "and its mark goes")
	check_eq(by_id[&"both"].symbols.size(), 2, "the unchosen overlap keeps both symbols")
	var again := DialogueRunner.new(_def(), {}, {}, seen)
	again.start()
	again.advance()
	again.advance()
	check(not again.current_choices()[2].temporary_active, "seen carries over to a later conversation")


func test_panel_assembly_follows_the_spec() -> void:
	var p := UiDialoguePanel.new()
	add_child(p)
	p.size = Vector2(1200, 440)
	await get_tree().process_frame
	var s := UiTokens.DIALOGUE_ART_SCALE
	check(p.base.texture != null, "approved base texture loads")
	# Approved slice lines L100 T180 R100 B100, measured from the PNG's edge; the trimmed outer
	# ring (padding + light edge line) shifts the region and margins by the same amount.
	var t := UiTokens.DIALOGUE_EDGE_TRIM
	check_eq([p.base.patch_margin_left + t, p.base.patch_margin_top + t, p.base.patch_margin_right + t,
		p.base.patch_margin_bottom + t], [100, 180, 100, 100], "nine-slice L100 T180 R100 B100")
	check_eq(p.base.region_rect.position, Vector2(t, t), "region skips the trimmed ring")
	check_eq(p.base.position, Vector2(t, t), "base drawn where the untrimmed PNG would be")
	check_eq(p.art.size, Vector2(1200, 440) / s, "art layer in source px")
	check_eq(p.rail_left.position, Vector2(14, 153), "left rail at (14, 153)")
	var w := 1200.0 / s
	var star_x := floorf((w - 86.0) / 2.0) + 12.0
	check_eq(p.star.position, Vector2(star_x, 124), "star position from the formula")
	check_eq(p.star.size, Vector2(86, 81), "star keeps its native size")
	check_eq(p.rail_right.position, Vector2(star_x + 86 - 8, 153), "right rail from 8 px inside the star")
	check_eq(p.rail_left.size.y, 22.0, "rails keep their height")
	check(not p.tail_left.visible and not p.tail_up.visible, "no tail by default")
	p.tail = UiDialoguePanel.Tail.LEFT
	await get_tree().process_frame
	check(p.tail_left.visible and not p.tail_up.visible, "one tail at a time")
	check_eq(p.tail_left.position.x, -185.0 + 12.0, "left tail overlaps 12 px")
	check(p.tail_left.get_index() < p.base.get_index(), "tail drawn behind the panel")
	p.tail = UiDialoguePanel.Tail.UP
	p.tail_offset = 0.0
	await get_tree().process_frame
	check_eq(p.tail_up.position, Vector2(100, -162 + 12), "up tail at the start of its edge")
	check_eq(p.tail_up.size, Vector2(196, 162), "tail keeps its native size")
	for n in [p.art, p.base, p.star, p.rail_left, p.tail_up, p.speaker_label, p.body]:
		check_eq(n.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s ignores the mouse" % n.name)
	var body := p.body_rect()
	check(body.position.y >= (124 + 81) * s, "body starts below the star")
	check(body.end.y <= 440 - 100 * s + 0.5, "body clear of the bottom frame")
	p.set_speaker("Dame Vespera", &"right")
	await get_tree().process_frame
	check(p.speaker_label.position.x > (star_x + 86) * s, "right speaker's name sits right of the star")
	p.queue_free()


func test_view_shows_speakers_and_choices() -> void:
	var view := DialogueView.new()
	UiTheme.apply(view)
	add_child(view)
	var r := DialogueRunner.new(_def(), {}, { "who": "you" })
	var closed := [false]
	view.closed.connect(func() -> void: closed[0] = true)
	view.open(r)
	await get_tree().process_frame
	check(view.is_open(), "open")
	check_eq(view.text_label.text, "Hello, you.", "line text")
	check_eq(view.panel.speaker_label.text, "Bo", "speaker in the header")
	check(view.right_portrait.active and not view.left_portrait.active, "active speaker highlighted")
	check(view.left_portrait.visible and view.right_portrait.visible, "both portraits from the start")
	check(view.right_portrait.placeholder, "question-mark placeholder until final portraits exist")
	check_eq(view.right_portrait.expression, &"smirk", "expression shown")
	check_eq(view.text_label.get_theme_font_size("font_size"), UiTokens.FONT_DIALOGUE, "dialogue text 24 px")
	r.advance()
	check(view.left_portrait.active and not view.right_portrait.active, "highlight moves to the new speaker")
	check_eq(view.right_portrait.expression, &"smirk", "listener keeps their expression")
	r.advance()
	await get_tree().process_frame
	var rows := view.choice_rows()
	check_eq(rows.size(), 5, "choice rows")
	check_eq(rows[1].text_label.get_theme_color("font_color"), UiTokens.QUEST, "quest choice yellow")
	check_eq(rows[2].text_label.get_theme_color("font_color"), UiTokens.TEMPORARY_DIALOGUE, "temporary violet")
	check_eq(rows[3].text_label.get_theme_color("font_color"), UiTokens.QUEST, "overlap yellow")
	check_eq(rows[3].symbols.get_child_count(), 2, "overlap keeps both symbols")
	check_eq((rows[1].symbols.get_child(0) as UiDialogueSymbol).glyph(), "!", "offer shows !")
	check_eq((rows[3].symbols.get_child(0) as UiDialogueSymbol).glyph(), "?", "turn-in shows ?")
	check(not view.continue_label.visible, "no continue hint while choosing")
	var key := InputEventKey.new()
	key.keycode = KEY_4
	key.pressed = true
	view._unhandled_input(key)
	check(closed[0] and not view.visible, "number key picks a choice; 'end' closes the view")
	view.queue_free()


func test_portrait_lookup_falls_back_to_the_placeholder() -> void:
	var found := UiDialoguePortrait.find_texture("nobody_at_all", &"angry")
	check(found[1], "unknown portrait is a placeholder")
	check(found[0] != null, "placeholder still has the question-mark art")
