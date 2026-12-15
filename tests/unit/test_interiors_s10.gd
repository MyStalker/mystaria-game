extends TestCase
## S10: interior captions use the theme's label types and follow its text size, and reduced
## effects soften the click flare to a steady brighter outline.

const ATTIC := preload("res://data/interiors/attic.tres")


func _view() -> InteriorView:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	add_child(holder)
	var view := InteriorView.new()
	holder.add_child(view)
	view.size = holder.size
	view.setup(ATTIC, &"day")
	view.set_process(false)
	return view


func test_captions_use_theme_types_and_follow_the_text_size() -> void:
	var view := _view()
	check_eq(view._caption.theme_type_variation, &"DisplayTitle", "the caption is a DisplayTitle")
	var sizes := view.caption_sizes()
	check_eq(sizes.x, roundi(UiTokens.FONT_TITLE * UiTokens.INTERIOR_CAPTION_SCALE), "caption is the title size scaled for the art")
	check_eq(sizes.y, UiTokens.FONT_BODY, "the hint is the theme's body size")
	# A larger text size in the theme (what a text-scale setting would set) reaches both.
	var bigger := UiTheme.build().duplicate() as Theme
	bigger.set_font_size("font_size", "DisplayTitle", 40)
	bigger.set_font_size("font_size", "Label", 26)
	view.theme = bigger
	await get_tree().process_frame
	sizes = view.caption_sizes()
	check_eq(sizes.x, roundi(40 * UiTokens.INTERIOR_CAPTION_SCALE), "caption grows with the theme")
	check_eq(sizes.y, 26, "hint grows with the theme")
	view.get_parent().queue_free()


func test_reduced_effects_soften_the_flare() -> void:
	var view := _view()
	view.reduced_override = 1
	view.activate(&"storage")
	view._process(0.01)
	view._push_uniforms(true)
	var boost: float = view._glow_mat.get_shader_parameter("reduced_flare_boost")
	check(boost > 0.0 and boost < view.def.glow_config().flare_boost, "a gentler boost than the full flare (%.2f)" % boost)
	check(view._glow_mat.get_shader_parameter("reduced"), "drawn as the static thin outline")
	var first: float = view._slot_a.flare
	view._process(0.01)
	check_near(view._slot_a.flare, first, 0.001, "the flare holds steady (no pulse)")
	view.get_parent().queue_free()


func test_attic_hint_uses_theme_label() -> void:
	var attic := AtticScreen.new()
	add_child(attic)
	await get_tree().process_frame
	var hint := attic.get_node(^"Hint") as Label
	check_eq(hint.theme_type_variation, &"", "plain theme Label")
	check_eq(hint.get_theme_font_size(&"font_size"), UiTokens.FONT_BODY, "body size from the theme")
	attic.queue_free()
