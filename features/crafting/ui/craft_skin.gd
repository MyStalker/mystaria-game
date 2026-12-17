class_name CraftSkin
extends RefCounted
## The blacksmithing profession skin over the shared theme (S08): the approved crafting art
## (assets/ui/crafting, UiTokens.CRAFT_*) as Godot theme type variations, plus the small drawn
## pieces the crafting screens share (grade badges, material status marks, placeholder operation
## icons, item icons). Every crafting control reads its look from here, so a later profession can
## ship its own skin without touching the screens.
##
## The painted controls are runtime derivatives several times larger than they display, so each
## is resampled once (UiTheme.tex_sized) to its display height and nine-sliced at that size.
##
## Type variations added to the shared UiTheme:
##   CraftPrimaryButton (B07), CraftSecondaryButton (B08), CraftTab (B01 active / inactive),
##   CraftRow (B02), CraftDropdown (B05a, its list B05b), CraftSearch (B06a), CraftQuantity (B09),
##   CraftCard (B10), CraftDrawer (plain developer drawer), CraftStepper (quantity minus / plus),
##   CraftTitleInk (text on the A02 banner), CraftCategory (B04 label).

## Placeholder operation icons (E family has no art yet): drawn shapes per operation.
const OPERATIONS := [&"alloy", &"smelt", &"cast", &"forge", &"quench", &"assemble", &"press",
		&"sinter", &"carve"]

static var _theme: Theme
static var _boxes := {}


## The shared theme plus the crafting variations. Cached.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.merge_with(UiTheme.build())
	_buttons(t)
	_fields(t)
	_panels(t)
	_labels(t)
	_theme = t
	return t


## Sets the crafting theme and linear filtering on a root control.
static func apply(root: Control) -> void:
	root.theme = theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


# --- Style boxes -------------------------------------------------------------------------------

## A nine-slice box from crafting art `id`, resampled so its painted height is `height` logical
## px. `cap` (left, top, right, bottom) is how much of each edge stays unstretched, in logical px;
## `content` the content margins. `tint` modulates the art (hover, pressed, disabled).
static func box(id: String, height: float, cap: Array, content: Array, tint: Color = Color.WHITE) -> StyleBox:
	var key := "%s@%s:%s:%s:%s" % [id, height, cap, content, tint]
	if _boxes.has(key):
		return _boxes[key]
	var src := UiTheme.tex(id)
	var out: StyleBox
	if src == null:
		out = UiTheme.placeholder_box(UiTokens.INK)
	else:
		var k := height / float(src.get_height())
		var scaled := UiTheme.tex_sized(id, Vector2i(maxi(1, roundi(src.get_width() * k)), roundi(height)))
		var sb := StyleBoxTexture.new()
		sb.texture = scaled
		sb.texture_margin_left = cap[0]
		sb.texture_margin_top = cap[1]
		sb.texture_margin_right = cap[2]
		sb.texture_margin_bottom = cap[3]
		sb.content_margin_left = content[0]
		sb.content_margin_top = content[1]
		sb.content_margin_right = content[2]
		sb.content_margin_bottom = content[3]
		sb.modulate_color = tint
		out = sb
	_boxes[key] = out
	return out


## B10: the card and tooltip backing (charcoal / maroon, bronze-copper outline).
static func card_box() -> StyleBox:
	var src := UiTheme.tex(UiTokens.CRAFT_TOOLTIP)
	var h := (src.get_height() if src != null else 438) * UiTokens.CRAFT_CARD_SCALE
	return box(UiTokens.CRAFT_TOOLTIP, h, [34, 34, 34, 34], [UiTokens.SPACE_XL + 4, UiTokens.SPACE_XL, UiTokens.SPACE_XL + 4, UiTokens.SPACE_XL])


## A compact B10 for tooltips.
static func tooltip_box() -> StyleBox:
	var src := UiTheme.tex(UiTokens.CRAFT_TOOLTIP)
	var h := (src.get_height() if src != null else 438) * 0.32
	return box(UiTokens.CRAFT_TOOLTIP, h, [22, 22, 22, 22], [UiTokens.SPACE_L, UiTokens.SPACE_M, UiTokens.SPACE_L, UiTokens.SPACE_M])


static func _focus() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = UiTokens.GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_expand_margin_all(3)
	return sb


## Normal / hover / pressed / disabled states from one painted backing (disabled is a muted copy
## of the same design, approved correction).
static func _states(t: Theme, type: String, id: String, height: float, cap: Array, content: Array,
		pressed_tint: Color = Color(0.82, 0.78, 0.78)) -> void:
	t.set_stylebox("normal", type, box(id, height, cap, content))
	t.set_stylebox("hover", type, box(id, height, cap, content, Color(1.18, 1.12, 1.08)))
	t.set_stylebox("pressed", type, box(id, height, cap, content, pressed_tint))
	t.set_stylebox("hover_pressed", type, box(id, height, cap, content, pressed_tint * 1.1))
	t.set_stylebox("disabled", type, box(id, height, cap, content, Color(0.55, 0.52, 0.55, 0.7)))
	t.set_stylebox("focus", type, _focus())


static func _buttons(t: Theme) -> void:
	var h := UiTokens.CRAFT_CONTROL_HEIGHT
	var semibold := UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD)
	for spec in [["CraftPrimaryButton", UiTokens.CRAFT_BUTTON_PRIMARY], ["CraftSecondaryButton", UiTokens.CRAFT_BUTTON_SECONDARY]]:
		var type: String = spec[0]
		t.set_type_variation(type, "Button")
		_states(t, type, spec[1], h, [28, 18, 28, 18], [UiTokens.SPACE_XL, UiTokens.SPACE_S, UiTokens.SPACE_XL, UiTokens.SPACE_S])
		t.set_font("font", type, semibold)
		t.set_font_size("font_size", type, UiTokens.FONT_BODY)
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(c, type, UiTokens.IVORY)
		t.set_color("font_pressed_color", type, UiTokens.GOLD)
		t.set_color("font_hover_pressed_color", type, UiTokens.GOLD)
		t.set_color("font_disabled_color", type, Color(UiTokens.MIST, 0.55))

	# B01 tabs: inactive charcoal, active (pressed toggle) crimson.
	t.set_type_variation("CraftTab", "Button")
	var tab_cap := [44, 18, 44, 18]
	var tab_content := [UiTokens.SPACE_XXL + 8, UiTokens.SPACE_S, UiTokens.SPACE_XXL + 8, UiTokens.SPACE_S]
	t.set_stylebox("normal", "CraftTab", box(UiTokens.CRAFT_TAB_INACTIVE, h, tab_cap, tab_content))
	t.set_stylebox("hover", "CraftTab", box(UiTokens.CRAFT_TAB_INACTIVE, h, tab_cap, tab_content, Color(1.3, 1.22, 1.18)))
	t.set_stylebox("pressed", "CraftTab", box(UiTokens.CRAFT_TAB_ACTIVE, h, tab_cap, tab_content))
	t.set_stylebox("hover_pressed", "CraftTab", box(UiTokens.CRAFT_TAB_ACTIVE, h, tab_cap, tab_content, Color(1.1, 1.06, 1.04)))
	t.set_stylebox("disabled", "CraftTab", box(UiTokens.CRAFT_TAB_INACTIVE, h, tab_cap, tab_content, Color(0.6, 0.58, 0.6, 0.7)))
	t.set_stylebox("focus", "CraftTab", _focus())
	t.set_font("font", "CraftTab", UiTheme.heading_font())
	t.set_font_size("font_size", "CraftTab", UiTokens.FONT_BODY + 2)
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, "CraftTab", UiTokens.MIST)
	t.set_color("font_pressed_color", "CraftTab", UiTokens.IVORY)
	t.set_color("font_hover_pressed_color", "CraftTab", UiTokens.IVORY)

	# B02 recipe rows (B03 selection is drawn over by CraftRecipeRow).
	t.set_type_variation("CraftRow", "Button")
	var row_cap := [26, 16, 26, 16]
	var row_content := [UiTokens.SPACE_M, UiTokens.SPACE_XS, UiTokens.SPACE_L, UiTokens.SPACE_XS]
	var row_tint := Color(1, 1, 1, UiTokens.CRAFT_ROW_ALPHA)
	t.set_stylebox("normal", "CraftRow", box(UiTokens.CRAFT_STONE_BAR, UiTokens.CRAFT_ROW_HEIGHT, row_cap, row_content, row_tint))
	t.set_stylebox("hover", "CraftRow", box(UiTokens.CRAFT_STONE_BAR, UiTokens.CRAFT_ROW_HEIGHT, row_cap, row_content, Color(1.25, 1.18, 1.15)))
	t.set_stylebox("pressed", "CraftRow", box(UiTokens.CRAFT_STONE_BAR, UiTokens.CRAFT_ROW_HEIGHT, row_cap, row_content))
	t.set_stylebox("hover_pressed", "CraftRow", box(UiTokens.CRAFT_STONE_BAR, UiTokens.CRAFT_ROW_HEIGHT, row_cap, row_content, Color(1.12, 1.08, 1.06)))
	t.set_stylebox("disabled", "CraftRow", box(UiTokens.CRAFT_STONE_BAR, UiTokens.CRAFT_ROW_HEIGHT, row_cap, row_content, Color(0.7, 0.68, 0.7, 0.6)))
	t.set_stylebox("focus", "CraftRow", _focus())
	t.set_font("font", "CraftRow", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	t.set_font_size("font_size", "CraftRow", UiTokens.FONT_BODY)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "CraftRow", UiTokens.IVORY)
	t.set_color("font_disabled_color", "CraftRow", Color(UiTokens.MIST, 0.55))

	# Quantity minus / plus: bare glyphs over the B09 capsule (separate live hit zones).
	t.set_type_variation("CraftStepper", "Button")
	var none := StyleBoxEmpty.new()
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(UiTokens.IVORY, 0.08)
	hover.set_corner_radius_all(18)
	for s in ["normal", "disabled", "focus"]:
		t.set_stylebox(s, "CraftStepper", none)
	for s in ["hover", "pressed", "hover_pressed"]:
		t.set_stylebox(s, "CraftStepper", hover)
	t.set_font("font", "CraftStepper", UiTheme.ui_font(UiTheme.WGHT_BOLD))
	t.set_font_size("font_size", "CraftStepper", UiTokens.FONT_SECTION)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "CraftStepper", UiTokens.IVORY)
	t.set_color("font_disabled_color", "CraftStepper", Color(UiTokens.MIST, 0.35))

	# Plain developer controls (no painted art, by design).
	t.set_type_variation("CraftDevButton", "Button")
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(UiTokens.INDIGO, 0.9), "hover": UiTokens.TWILIGHT,
			"pressed": UiTokens.TWILIGHT.lightened(0.15), "hover_pressed": UiTokens.TWILIGHT.lightened(0.2),
			"disabled": Color(UiTokens.INDIGO, 0.4)}[s]
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(UiTokens.SPACE_S)
		if s.contains("pressed"):
			sb.border_color = UiTokens.GOLD
			sb.set_border_width_all(1)
		t.set_stylebox(s, "CraftDevButton", sb)
	t.set_font_size("font_size", "CraftDevButton", UiTokens.FONT_DENSE)
	t.set_color("font_pressed_color", "CraftDevButton", UiTokens.GOLD)
	t.set_color("font_hover_pressed_color", "CraftDevButton", UiTokens.GOLD)


static func _fields(t: Theme) -> void:
	var h := UiTokens.CRAFT_CONTROL_HEIGHT
	# B05a closed dropdown (ivory; its rough fringe is intentional) with the B11 triangle.
	t.set_type_variation("CraftDropdown", "OptionButton")
	_states(t, "CraftDropdown", UiTokens.CRAFT_DROPDOWN_CLOSED, h, [24, 18, 24, 18],
			[UiTokens.SPACE_XL, UiTokens.SPACE_S, UiTokens.SPACE_XL, UiTokens.SPACE_S], Color(0.92, 0.9, 0.86))
	t.set_font("font", "CraftDropdown", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	t.set_font_size("font_size", "CraftDropdown", UiTokens.FONT_BODY)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "CraftDropdown", UiTokens.CRAFT_PARCHMENT_TEXT)
	t.set_icon("arrow", "CraftDropdown", disclosure_texture(true, UiTokens.CRAFT_DISCLOSURE_WIDTH))
	t.set_constant("arrow_margin", "CraftDropdown", UiTokens.SPACE_XL)

	# B06a search field (the B06b magnifier sits beside the text, see CraftCatalogue).
	t.set_type_variation("CraftSearch", "LineEdit")
	var field := box(UiTokens.CRAFT_SEARCH_FIELD, h, [28, 18, 28, 18],
			[UiTokens.SPACE_XL + UiTokens.CRAFT_SEARCH_ICON + UiTokens.SPACE_S, UiTokens.SPACE_S, UiTokens.SPACE_XL, UiTokens.SPACE_S])
	for s in ["normal", "focus", "read_only"]:
		t.set_stylebox(s, "CraftSearch", field)
	t.set_color("font_color", "CraftSearch", UiTokens.IVORY)
	t.set_color("font_placeholder_color", "CraftSearch", Color(UiTokens.MIST, 0.6))
	t.set_color("caret_color", "CraftSearch", UiTokens.GOLD)
	t.set_font_size("font_size", "CraftSearch", UiTokens.FONT_BODY)


## Styles the open list of a CraftDropdown (B05b backing, B03 highlight on the hovered entry).
static func style_dropdown_list(popup: PopupMenu) -> void:
	var src := UiTheme.tex(UiTokens.CRAFT_DROPDOWN_OPEN)
	var h := (src.get_height() if src != null else 537) * 0.5
	popup.add_theme_stylebox_override("panel", box(UiTokens.CRAFT_DROPDOWN_OPEN, h, [36, 36, 36, 36],
			[UiTokens.SPACE_M, UiTokens.SPACE_M, UiTokens.SPACE_M, UiTokens.SPACE_M]))
	popup.add_theme_stylebox_override("hover", box(UiTokens.CRAFT_SELECTION, 44.0, [30, 10, 30, 10], [8, 4, 8, 4]))
	popup.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	popup.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	popup.add_theme_color_override("font_color", UiTokens.MIST)
	popup.add_theme_color_override("font_hover_color", UiTokens.IVORY)
	popup.add_theme_constant_override("v_separation", UiTokens.SPACE_M)
	popup.add_theme_constant_override("item_start_padding", UiTokens.SPACE_L)
	popup.add_theme_constant_override("item_end_padding", UiTokens.SPACE_L)


static func _panels(t: Theme) -> void:
	t.set_type_variation("CraftCard", "PanelContainer")
	t.set_stylebox("panel", "CraftCard", card_box())
	t.set_type_variation("CraftQuantity", "PanelContainer")
	t.set_stylebox("panel", "CraftQuantity", box(UiTokens.CRAFT_QUANTITY, UiTokens.CRAFT_QUANTITY_SIZE.y, [28, 18, 28, 18], [UiTokens.SPACE_S, 2, UiTokens.SPACE_S, 2]))
	t.set_type_variation("CraftDrawer", "PanelContainer")
	var drawer := StyleBoxFlat.new()
	drawer.bg_color = Color(UiTokens.NIGHT, 0.97)
	drawer.border_color = Color(UiTokens.MIST, 0.35)
	drawer.set_border_width_all(1)
	drawer.set_content_margin_all(UiTokens.SPACE_L)
	t.set_stylebox("panel", "CraftDrawer", drawer)
	t.set_type_variation("CraftDrawerTab", "Button")
	# Tooltips on crafting controls use the B10 backing (see tooltip()).
	t.set_stylebox("panel", "TooltipPanel", tooltip_box())
	t.set_color("font_color", "TooltipLabel", UiTokens.IVORY)


static func _labels(t: Theme) -> void:
	for v in [["CraftTitleInk", UiTheme.heading_font(UiTheme.WGHT_BOLD), UiTokens.FONT_TITLE, UiTokens.CRAFT_PARCHMENT_TEXT],
			["CraftCategory", UiTheme.heading_font(UiTheme.WGHT_SEMIBOLD), UiTokens.FONT_BODY + 2, UiTokens.IVORY],
			["CraftBody", UiTheme.ui_font(), UiTokens.FONT_BODY, UiTokens.TEXT],
			["CraftDim", UiTheme.ui_font(), UiTokens.FONT_DENSE + 2, UiTokens.TEXT_DIM],
			["CraftWarn", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD), UiTokens.FONT_DENSE + 2, UiTokens.WARNING],
			["CraftGood", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD), UiTokens.FONT_BODY, UiTokens.STAMINA],
			["CraftAccent", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD), UiTokens.FONT_BODY, UiTokens.GOLD]]:
		t.set_type_variation(v[0], "Label")
		t.set_font("font", v[0], v[1])
		t.set_font_size("font_size", v[0], v[2])
		t.set_color("font_color", v[0], v[3])


# --- Small builders ----------------------------------------------------------------------------

## A label with a type variation (HeadingLabel, SectionLabel, CraftDim, CraftWarn ...).
static func label(text: String, variation: String = "CraftBody", wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if wrap:
		# A wrapped label has no width of its own, so it takes the room its row offers.
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A themed button with the B10 tooltip. `variation` is CraftPrimaryButton, CraftSecondaryButton,
## CraftTab, CraftRow, CraftDevButton or CraftStepper.
static func button(text: String, action: Callable, variation: String = "CraftSecondaryButton",
		min_size: Vector2 = Vector2.ZERO, tooltip: String = "") -> Button:
	var b := TipButton.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = min_size
	b.tooltip_text = tooltip
	if action.is_valid():
		b.pressed.connect(action)
	return b


static func vbox(separation: int = UiTokens.SPACE_M) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation: int = UiTokens.SPACE_M) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


## A03 (horizontal) or A04 (vertical) gold / ember divider.
static func divider(vertical: bool = false, alpha: float = UiTokens.CRAFT_DIVIDER_ALPHA) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UiTheme.tex(UiTokens.CRAFT_DIVIDER_VERTICAL if vertical else UiTokens.CRAFT_DIVIDER)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.modulate = Color(1, 1, 1, alpha)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		r.custom_minimum_size = Vector2(UiTokens.CRAFT_DIVIDER_HEIGHT, 0)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		r.custom_minimum_size = Vector2(0, UiTokens.CRAFT_DIVIDER_HEIGHT)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## A05 borderless charcoal / russet wash, stretched behind a section (ignores the mouse).
static func wash(alpha: float = 0.75) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UiTheme.tex(UiTokens.CRAFT_WASH)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.modulate = Color(1, 1, 1, alpha)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


## B11 disclosure triangle resampled to `width` (it points down; `open` false rotates it to point
## right, for a collapsed category).
static func disclosure_texture(open: bool, width: float) -> Texture2D:
	var key := "disclosure:%s:%s" % [open, width]
	if _boxes.has(key):
		return _boxes[key]
	var src := UiTheme.tex(UiTokens.CRAFT_DISCLOSURE)
	var out: Texture2D = null
	if src != null:
		var h := maxi(1, roundi(width * src.get_height() / float(src.get_width())))
		var img := UiTheme.tex_sized(UiTokens.CRAFT_DISCLOSURE, Vector2i(roundi(width), h)).get_image()
		if not open:
			img = img.duplicate()
			img.rotate_90(COUNTERCLOCKWISE)
		out = ImageTexture.create_from_image(img)
	_boxes[key] = out
	return out


## Rich tooltip on the B10 backing: first line as a title, the rest as details.
static func tooltip(for_text: String) -> Control:
	if for_text.is_empty():
		return null
	var lines := for_text.split("\n")
	var col := vbox(UiTokens.SPACE_XS)
	var title := Label.new()
	title.text = lines[0]
	title.add_theme_font_override("font", UiTheme.heading_font())
	title.add_theme_font_size_override("font_size", UiTokens.FONT_BODY + 2)
	title.add_theme_color_override("font_color", UiTokens.IVORY)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 320
	col.add_child(title)
	for i in range(1, lines.size()):
		var l := Label.new()
		l.text = lines[i]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 320
		l.add_theme_font_override("font", UiTheme.ui_font())
		l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
		l.add_theme_color_override("font_color", UiTokens.MIST)
		col.add_child(l)
	# The tooltip popup itself takes the B10 backing, whatever theme it inherits.
	col.tree_entered.connect(func() -> void:
		var popup := col.get_parent()
		if popup is Window:
			(popup as Window).add_theme_stylebox_override("panel", tooltip_box()))
	return col


## A Button whose tooltip uses the crafting tooltip (B10).
class TipButton extends Button:
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE

	func _make_custom_tooltip(for_text: String) -> Object:
		return CraftSkin.tooltip(for_text)


## A Control whose tooltip uses the crafting tooltip (for drawn widgets).
class TipControl extends Control:
	func _make_custom_tooltip(for_text: String) -> Object:
		return CraftSkin.tooltip(for_text)


# --- Drawn pieces ------------------------------------------------------------------------------

## The grade colour (UiTokens.GRADE_COLORS) and letter ink for a CraftGrade int.
static func grade_colour(grade: int) -> Color:
	return UiTokens.grade_color(StringName(CraftGrade.letter(grade)))


static func grade_ink(grade: int) -> Color:
	return UiTokens.GRADE_TEXT.get(StringName(CraftGrade.letter(grade)), UiTokens.IVORY)


## Draws a compact grade badge (letter always; F also gets a cross) into `rect` of `ci`. The
## painted grade disc (Morrie's 09 shared UI, its letter in the Lanternwood paint) when it is in
## the project; the letter stays in the badge's tooltip for screen readers. F keeps a small cross
## mark at the disc's foot, so failure never reads by colour alone.
static func draw_grade(ci: CanvasItem, rect: Rect2, grade: int) -> void:
	var side := minf(rect.size.x, rect.size.y)
	var art := CraftSharedArt.grade(CraftGrade.letter(grade), side)
	if art != null:
		var sq := Rect2(rect.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))
		ci.draw_texture_rect(art, sq, false)
		if grade_has_cross(grade):
			var m := sq.size * 0.16
			var c := sq.end - m * 1.1
			var w := maxf(1.5, side * 0.06)
			ci.draw_line(c - m * 0.5, c + m * 0.5, Color(UiTokens.HEALTH, 0.95), w, true)
			ci.draw_line(c + Vector2(-m.x, m.y) * 0.5, c + Vector2(m.x, -m.y) * 0.5, Color(UiTokens.HEALTH, 0.95), w, true)
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = grade_colour(grade)
	sb.border_color = Color(UiTokens.NIGHT, 0.7) if grade != CraftGrade.F else Color(UiTokens.MIST, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(rect.size.y * 0.22))
	ci.draw_style_box(sb, rect)
	var font := UiTheme.ui_font(UiTheme.WGHT_BOLD)
	var fs := int(rect.size.y * 0.66)
	var text := CraftGrade.letter(grade)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := grade_ink(grade)
	if grade_has_cross(grade):
		# F: dark with a cross behind the letter, so it never reads by colour alone.
		var d := rect.size * 0.3
		var c := rect.get_center()
		ci.draw_line(c - d, c + d, Color(UiTokens.HEALTH, 0.9), maxf(2.0, rect.size.y * 0.08))
		ci.draw_line(c + Vector2(-d.x, d.y), c + Vector2(d.x, -d.y), Color(UiTokens.HEALTH, 0.9), maxf(2.0, rect.size.y * 0.08))
	ci.draw_string(font, Vector2(rect.get_center().x - tw * 0.5, rect.get_center().y + fs * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## F is the one grade drawn with a cross as well as its letter and colour.
static func grade_has_cross(grade: int) -> bool:
	return grade == CraftGrade.F


## A grade badge control (letter + colour, F with a cross), `side` logical px square.
static func grade_badge(grade: int, side: float = UiTokens.CRAFT_GRADE_BADGE) -> Control:
	var c := TipControl.new()
	c.custom_minimum_size = Vector2(side, side)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = "Grade %s" % CraftGrade.letter(grade)
	c.draw.connect(func() -> void: draw_grade(c, Rect2(Vector2.ZERO, c.size), grade))
	return c


enum Status { READY, SHORT, MISSING }


static func status_colour(status: Status) -> Color:
	match status:
		Status.READY: return UiTokens.CRAFT_STATUS_READY
		Status.SHORT: return UiTokens.CRAFT_STATUS_SHORT
	return UiTokens.CRAFT_STATUS_MISSING


static func status_word(status: Status) -> String:
	match status:
		Status.READY: return "Ready"
		Status.SHORT: return "Not enough"
	return "Missing"


## Material status marker: a tick, a half disc or a cross in a ring, so the three states differ in
## shape as well as colour. Painted marks (09 craft icons) when present, else drawn (D03).
static func draw_status(ci: CanvasItem, c: Vector2, r: float, status: Status) -> void:
	var art := CraftSharedArt.status_icon(int(status), r * 2.4)
	if art != null:
		var s := r * 2.4
		ci.draw_texture_rect(art, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false)
		return
	var col := status_colour(status)
	ci.draw_circle(c, r, Color(UiTokens.NIGHT, 0.9))
	ci.draw_arc(c, r, 0.0, TAU, 28, col, 2.0, true)
	var w := maxf(2.0, r * 0.22)
	match status:
		Status.READY:
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.45, 0), c + Vector2(-r * 0.1, r * 0.38), c + Vector2(r * 0.5, -r * 0.4)]), col, w, true)
		Status.SHORT:
			var pts := PackedVector2Array([c + Vector2(0, -r * 0.6)])
			for i in 13:
				var a := -PI * 0.5 + PI * i / 12.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.6)
			ci.draw_colored_polygon(pts, col)
		Status.MISSING:
			var d := r * 0.42
			ci.draw_line(c - Vector2(d, d), c + Vector2(d, d), col, w, true)
			ci.draw_line(c + Vector2(-d, d), c + Vector2(d, -d), col, w, true)


## Operation icon around `c`, radius `r`: Morrie's painted icon (09 craft icons) when present,
## faded by `ink`'s alpha; otherwise the drawn placeholder shape in `ink`.
static func draw_operation(ci: CanvasItem, c: Vector2, r: float, operation: StringName, ink: Color) -> void:
	var art := CraftSharedArt.operation_icon(operation, r * 2.5)
	if art != null:
		var s := r * 2.5
		ci.draw_texture_rect(art, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, ink.a))
		return
	draw_operation_shape(ci, c, r, operation, ink)


## The drawn placeholder operation icon (E01 to E08 before the painted set), in `ink`.
static func draw_operation_shape(ci: CanvasItem, c: Vector2, r: float, operation: StringName, ink: Color) -> void:
	var k := r / 12.0
	var p := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v: Vector2 in pts:
			out.append(c + v * k)
		return out
	match operation:
		&"smelt":  # flame
			ci.draw_colored_polygon(p.call([Vector2(0, -12), Vector2(8, 4), Vector2(4, 11), Vector2(-4, 11), Vector2(-8, 4)]), ink)
		&"alloy":  # crucible with a stir
			ci.draw_colored_polygon(p.call([Vector2(-10, -6), Vector2(10, -6), Vector2(7, 10), Vector2(-7, 10)]), ink)
			ci.draw_arc(c + Vector2(0, -9) * k, 4.0 * k, PI, TAU, 8, ink, 2.0 * k)
		&"cast":  # mould
			ci.draw_rect(Rect2(c + Vector2(-11, -4) * k, Vector2(22, 12) * k), ink)
			ci.draw_rect(Rect2(c + Vector2(-6, -4) * k, Vector2(12, 6) * k), Color(UiTokens.NIGHT, 0.9))
			ci.draw_colored_polygon(p.call([Vector2(-3, -12), Vector2(3, -12), Vector2(1, -5), Vector2(-1, -5)]), ink)
		&"forge":  # hammer
			ci.draw_rect(Rect2(c + Vector2(-10, -10) * k, Vector2(20, 8) * k), ink)
			ci.draw_rect(Rect2(c + Vector2(-2, -2) * k, Vector2(4, 13) * k), ink)
		&"quench":  # drop
			ci.draw_colored_polygon(p.call([Vector2(0, -12), Vector2(7, 2), Vector2(5, 8), Vector2(0, 11), Vector2(-5, 8), Vector2(-7, 2)]), ink)
		&"assemble":  # head on a handle
			ci.draw_rect(Rect2(c + Vector2(-10, -9) * k, Vector2(20, 5) * k), ink)
			ci.draw_rect(Rect2(c + Vector2(-1.5, -9) * k, Vector2(3, 20) * k), ink)
		&"press":  # crushing: a block between plates
			ci.draw_rect(Rect2(c + Vector2(-11, -11) * k, Vector2(22, 4) * k), ink)
			ci.draw_rect(Rect2(c + Vector2(-11, 7) * k, Vector2(22, 4) * k), ink)
			ci.draw_rect(Rect2(c + Vector2(-6, -5) * k, Vector2(12, 10) * k), ink)
		&"sinter":  # three fused grains
			for v in [Vector2(-5, 3), Vector2(5, 3), Vector2(0, -5)]:
				ci.draw_circle(c + v * k, 5.5 * k, ink)
		&"carve":  # blade
			ci.draw_colored_polygon(p.call([Vector2(-11, 9), Vector2(6, -10), Vector2(10, -6), Vector2(-7, 11)]), ink)
		_:
			ci.draw_circle(c, 8.0 * k, ink)


## Draws an item's icon (UiTheme.item_icon art, or the slot's initials disc where an item has no
## art yet: F family placeholder) into `rect`.
static func draw_item(ci: CanvasItem, rect: Rect2, item_id: StringName, alpha: float = 1.0) -> void:
	var def := CraftItems.def(item_id) if item_id != &"" else null
	var icon := UiTheme.item_icon(def) if def != null else null
	if icon != null:
		ci.draw_texture_rect(icon, rect, false, Color(1, 1, 1, alpha))
		return
	var c := rect.get_center()
	var radius := rect.size.x * 0.4
	var fill: Color = def.placeholder_color if def != null else UiTokens.TWILIGHT
	ci.draw_circle(c, radius, Color(fill, alpha))
	ci.draw_arc(c, radius, 0, TAU, 40, Color(UiTokens.GOLD.darkened(0.3), 0.8 * alpha), maxf(1.5, rect.size.x * 0.02), true)
	var shown := def.display_name if def != null else String(item_id).capitalize()
	var initials := ""
	for w in shown.split(" ", false).slice(0, 2):
		initials += w.substr(0, 1).to_upper()
	var font := UiTheme.heading_font()
	var fs := int(rect.size.x * 0.3)
	var tw := font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := UiTokens.INK if fill.get_luminance() > 0.45 else UiTokens.IVORY
	ci.draw_string(font, c + Vector2(-tw * 0.5, fs * 0.35), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, alpha))


## "2 Coal, 1 Wooden handle" from {item_id: qty}.
static func item_list(items: Dictionary) -> String:
	return CraftUi.item_list(items)


static func num(value: float) -> String:
	return CraftUi.num(value)


static func clear(node: Node) -> void:
	CraftUi.clear(node)


## An item icon control (art, or the initials placeholder), `side` logical px square.
static func item_icon(item_id: StringName, side: float, alpha: float = 1.0) -> Control:
	var c := TipControl.new()
	c.custom_minimum_size = Vector2(side, side)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: draw_item(c, Rect2(Vector2.ZERO, c.size), item_id, alpha))
	return c
