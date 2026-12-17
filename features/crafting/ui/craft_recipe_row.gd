class_name CraftRecipeRow
extends Button
## One recipe in the catalogue: the B02 stone strip (theme type CraftRow), the B03 deep-crimson
## selection wash over it when selected, the finished item's icon and the recipe name. A recipe
## whose tier is not open yet is muted, shows the lock badge (D10 placeholder) and cannot be
## picked.

var recipe_id: StringName = &""
var locked := false
var selected := false:
	set(v):
		selected = v
		if _wash != null:
			_wash.visible = v
		_light()

var _wash: TextureRect
var _name: Label


func _init() -> void:
	theme_type_variation = "CraftRow"
	custom_minimum_size = Vector2(0, UiTokens.CRAFT_ROW_HEIGHT)
	focus_mode = Control.FOCUS_NONE
	_wash = TextureRect.new()
	_wash.texture = UiTheme.tex(UiTokens.CRAFT_SELECTION)
	_wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wash.stretch_mode = TextureRect.STRETCH_SCALE
	_wash.modulate = Color(1, 1, 1, UiTokens.CRAFT_SELECTION_ALPHA)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wash.offset_left = -UiTokens.SPACE_S
	_wash.offset_right = UiTokens.SPACE_S
	_wash.visible = false
	add_child(_wash)


func setup(recipe: CraftRecipe, unlocked: bool, tier_name: String) -> void:
	recipe_id = recipe.id
	locked = not unlocked
	disabled = locked
	var row := CraftSkin.hbox(UiTokens.SPACE_M)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UiTokens.SPACE_M
	row.offset_right = -UiTokens.SPACE_M
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(CraftSkin.item_icon(recipe.output_item(), UiTokens.CRAFT_ROW_ICON, 0.45 if locked else 1.0))
	_name = CraftSkin.label(recipe.display_name, "CraftBody")
	# The blacksmithing face; the letters light up when the recipe is chosen (Stalker, 2026-12-17).
	UiTheme.light_smithing_label(_name, selected)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.clip_text = true
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked:
		_name.add_theme_color_override("font_color", Color(UiTokens.MIST, 0.55))
	row.add_child(_name)
	var tip := PackedStringArray([recipe.display_name])
	if locked:
		var lock := TextureRect.new()
		lock.texture = UiTheme.tex("ui_badge_lock")
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.custom_minimum_size = Vector2(24, 24)
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lock)
		tip.append("Locked: opens with the %s tier." % tier_name)
	if recipe.description != "":
		tip.append(recipe.description)
	tooltip_text = "\n".join(tip)


func _light() -> void:
	if _name == null or locked:
		return
	UiTheme.light_smithing_label(_name, selected)


## True while the name's letters are lit (tests).
func lit() -> bool:
	return _name != null and _name.get_theme_color("font_color") == UiTokens.SMITH_TEXT_LIT


func display_name() -> String:
	return _name.text if _name != null else ""


func _make_custom_tooltip(for_text: String) -> Object:
	return CraftSkin.tooltip(for_text)
