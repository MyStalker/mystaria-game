extends TestCase
## F1 tokens and theme: every text token meets its contrast minimum on the surface it is meant for
## (4.5:1 text, 3:1 large text and essential shapes), every button / tab / slot variation has all
## six interaction states plus a focus style, and state changes never move a button's label (F3).


func test_ratio_helper_matches_known_values() -> void:
	check_near(UiTokens.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01, "black on white is 21:1")
	check_near(UiTokens.contrast(Color.WHITE, Color.WHITE), 1.0, 0.001, "white on white is 1:1")
	check_near(UiTokens.contrast(Color("777777"), Color.WHITE), 4.48, 0.02, "#777 on white is about 4.48:1")


func test_every_text_token_meets_its_contrast_minimum() -> void:
	check(UiTokens.TEXT_PAIRS.size() >= 20, "the text pair table covers the text tokens")
	for pair: Array in UiTokens.TEXT_PAIRS:
		var need := UiTokens.CONTRAST_SHAPE if pair[3] else UiTokens.CONTRAST_TEXT
		var ratio := UiTokens.contrast(pair[1], pair[2])
		check(ratio >= need, "%s: %.2f:1 (needs %.1f:1)" % [pair[0], ratio, need])


func test_essential_shapes_meet_three_to_one() -> void:
	for pair: Array in UiTokens.SHAPE_PAIRS:
		var ratio := UiTokens.contrast(pair[1], pair[2])
		check(ratio >= UiTokens.CONTRAST_SHAPE, "%s: %.2f:1 (needs 3:1)" % [pair[0], ratio])


func test_theme_text_colours_come_from_checked_tokens() -> void:
	# The label variations a screen uses must use a colour the table above checks.
	var checked := []
	for pair: Array in UiTokens.TEXT_PAIRS:
		checked.append(pair[1])
	var t := UiTheme.build()
	for type in ["Label", "HeadingLabel", "SectionLabel", "DenseLabel", "InkLabel", "InkDenseLabel",
			"DisplayTitle", "DisplayLabel", "DisplayInkLabel", "HudPrompt", "HudHint", "HudControls"]:
		var c := t.get_color("font_color", type)
		check(c in checked, "%s font colour %s is in the contrast table" % [type, c.to_html()])


func test_every_button_variation_has_six_states_and_a_focus_ring() -> void:
	var t := UiTheme.build()
	for type in ["Button", "SecondaryButton", "TabButton", "IconButton", "ToggleButton", "SecondaryToggleButton",
			"CheckBox", "CheckButton"]:
		# Godot's names: normal, hover, pressed (momentary), hover_pressed (selected and hovered),
		# disabled, focus (drawn over the others).
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			check(t.has_stylebox(state, type), "%s has a %s style" % [type, state])
		var focus := t.get_stylebox("focus", type)
		check(not (focus is StyleBoxEmpty), "%s focus is visible" % type)
	for type in ["HSlider", "LineEdit"]:
		check(t.has_stylebox("focus", type) and not (t.get_stylebox("focus", type) is StyleBoxEmpty),
				"%s has a visible focus ring" % type)


func test_toggle_variants_show_the_selected_art() -> void:
	var t := UiTheme.build()
	for pair: Array in [["ToggleButton", "Button"], ["SecondaryToggleButton", "SecondaryButton"], ["TabButton", "TabButton"]]:
		var on := t.get_stylebox("pressed", pair[0]) as StyleBoxTexture
		check(on != null, "%s pressed is painted" % pair[0])
	var tog := t.get_stylebox("pressed", "ToggleButton") as StyleBoxTexture
	var mom := t.get_stylebox("pressed", "Button") as StyleBoxTexture
	check(tog.texture != mom.texture, "a toggled-on primary shows the selected art, not the pressed art")


func test_states_share_content_margins_so_labels_never_jump() -> void:
	var t := UiTheme.build()
	for type in ["Button", "SecondaryButton", "TabButton", "IconButton", "ToggleButton"]:
		var ref := t.get_stylebox("normal", type)
		for state in ["hover", "pressed", "hover_pressed", "disabled"]:
			var sb := t.get_stylebox(state, type)
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				check_eq(sb.get_content_margin(side), ref.get_content_margin(side),
						"%s %s content margin %d matches normal" % [type, state, side])


func test_every_state_maps_its_painted_rim_onto_the_rect() -> void:
	# The rim of each state's art lands on the control's rect: its expand margins equal its own
	# transparent padding, measured per state (pilot finding 1: up to 7 px apart in the art).
	for family in ["ui_button_primary", "ui_button_secondary", "ui_tab", "ui_button_icon"]:
		for state in ["normal", "hover", "pressed", "selected", "disabled"]:
			var sb := UiTheme.button_state_box(family, state) as StyleBoxTexture
			check(sb != null, "%s %s is painted" % [family, state])
			if sb == null:
				continue
			var pad := UiTheme.state_pad(family, state)
			check_eq([sb.expand_margin_left, sb.expand_margin_top, sb.expand_margin_right, sb.expand_margin_bottom],
					[float(pad[0]), float(pad[1]), float(pad[2]), float(pad[3])], "%s %s rim on the rect" % [family, state])
	# The selected primary's bottom star no longer counts as rim (it used to stretch the measured
	# body 4 px taller than the other states, squashing the selected button).
	var h := UiTheme.tex("ui_button_primary_normal").get_height()
	var sel := UiTheme.rim_pad("ui_button_primary_selected")
	var normal := UiTheme.rim_pad("ui_button_primary_normal")
	var sel_h: int = h - sel[1] - sel[3]
	var normal_h: int = h - normal[1] - normal[3]
	check(absi(sel_h - normal_h) <= 2, "selected primary rim height within 2 px of normal (%d vs %d)" % [sel_h, normal_h])


func test_focus_ring_keeps_the_state_visible_underneath() -> void:
	var ring := UiTheme.focus_ring("ui_button_primary", [26, 12, 26, 12]) as StyleBoxTexture
	check(ring != null, "primary focus ring cut from the focused art")
	if ring == null:
		return
	check(not ring.draw_center, "the ring does not paint over the button body")
	var img := ring.texture.get_image()
	var c := img.get_size() / 2
	check(img.get_pixelv(c).a < 0.01, "the ring's centre is transparent")


func test_slot_overlays_are_centred_on_the_slot_body() -> void:
	for pair: Array in [["ui_slot_overlay_selected", "ui_slot_inventory_occupied"],
			["ui_slot_overlay_focus", "ui_slot_inventory_occupied"],
			["ui_slot_shimmer_overlay_selected", "ui_slot_shimmer_base"],
			["ui_slot_shimmer_overlay_focus", "ui_slot_shimmer_base"]]:
		var off := UiTheme.overlay_offset(pair[0], pair[1])
		var a := UiTheme.body_pad(pair[0])
		var b := UiTheme.body_pad(pair[1])
		var ca := Vector2((a[0] + 96 - a[2]) * 0.5, (a[1] + 96 - a[3]) * 0.5) + off
		var cb := Vector2((b[0] + 96 - b[2]) * 0.5, (b[1] + 96 - b[3]) * 0.5)
		check(ca.distance_to(cb) <= 0.75, "%s centred on %s (%.1f px off)" % [pair[0], pair[1], ca.distance_to(cb)])


func test_text_scale_rescales_the_shared_theme_live() -> void:
	var t := UiTheme.build()
	var body := t.get_font_size("font_size", "Label")
	var dense := t.get_font_size("font_size", "DenseLabel")
	UiTheme.set_text_scale(1.5)
	check_eq(t.get_font_size("font_size", "Label"), roundi(body * 1.5), "body text at 150 %")
	check_eq(t.get_font_size("font_size", "DenseLabel"), roundi(dense * 1.5), "dense text at 150 %")
	check_eq(UiTheme.font_px(16), 24, "overrides follow through font_px")
	UiTheme.set_text_scale(0.5)
	check_eq(UiTheme.text_scale(), 1.0, "text scale never goes below 100 %")
	check_eq(t.get_font_size("font_size", "Label"), body, "back to 100 %")
