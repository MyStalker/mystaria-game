class_name UiTheme
extends RefCounted
## Builds the shared Godot Theme for the dark watercolor UI from the pilot art in res://assets/ui.
## One Theme, built once and cached. Put it on the root Control of a new-style screen and set that
## root's texture_filter to LINEAR (UiTheme.apply() does both); the world keeps its pixel filtering.
##
## Type variations (set Control.theme_type_variation):
##   Labels   HeadingLabel, SectionLabel, DenseLabel, InkLabel, InkDenseLabel,
##            DisplayTitle, DisplayLabel, DisplayInkLabel (the swappable display face)
##   Buttons  (default = primary), SecondaryButton, TabButton, IconButton, and ToggleButton /
##            SecondaryToggleButton (primary / secondary art that shows "selected" while toggled on)
##   HUD text HudPrompt ("E: ..." prompts), HudHint (short messages), HudControls (controls line),
##            HudAlert (top-centre warnings), HudMessage (the backing pill they sit on)
##   Panels   MainFrame (dark watercolor wash; UiFrame adds the gold border), HudFrame (the same,
##            compact, for HUD windows), IvoryPanel
##
## Art notes (see docs/ui_pilot/INTEGRATION_REPORT.md):
## - Button art has transparent glow padding around the painted body. That padding is drawn with
##   expand margins, so the control's rect (and its hit region) is the painted body only.
## - Every state's painted rim is measured (rim_pad) and mapped onto the control's rect, and all
##   states share one content margin, so the label never moves when the state changes (F3).
##
## Six interaction states (F1): normal, hover, pressed, selected (toggled on), disabled, focused.
## Focus is a ring drawn OVER whichever state shows (focus_ring), so a focused button still shows
## whether it is hovered, pressed or selected. The ring is cut from the family's own "focused" art
## (its corner brackets and violet glow) and falls back to a flat FOCUS_RING outline.
##
## Text scale (F2): set_text_scale() rescales every font size in the shared theme in place, so all
## themed text follows live. Code that overrides a font size should pass it through font_px().

const WGHT_BOLD := 700
const WGHT_SEMIBOLD := 600
const WGHT_REGULAR := 400

static var _theme: Theme
static var _textures := {}
## Text scale (1.0 to 1.5) applied to every font size of the shared theme (F2).
static var _text_scale := 1.0
## [type, name] -> font size at 100 %, captured when the theme is built.
static var _base_font_sizes := {}


## Gives `root` the shared theme and linear UI filtering.
static func apply(root: Control) -> void:
	root.theme = build()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func build() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	var body := ui_font(WGHT_REGULAR)
	t.default_font = body
	t.default_font_size = UiTokens.FONT_BODY

	_labels(t)
	_buttons(t)
	_panels(t)
	_checks(t)
	_misc(t)
	_hud_text(t)
	_theme = t
	_capture_font_sizes()
	if not is_equal_approx(_text_scale, 1.0):
		_apply_text_scale()
	return t


# --- Text scale (F2) -----------------------------------------------------------------------------

## The current text scale (1.0 = 100 %).
static func text_scale() -> float:
	return _text_scale


## Scales every font size in the shared theme (1.0 to 1.5). Controls using the theme update live.
static func set_text_scale(s: float) -> void:
	s = clampf(s, 1.0, 1.5)
	if is_equal_approx(s, _text_scale):
		return
	_text_scale = s
	if _theme != null:
		_apply_text_scale()


## A font size for code that overrides one (add_theme_font_size_override): the size at 100 %
## times the current text scale.
static func font_px(base_size: int) -> int:
	return roundi(base_size * _text_scale)


static func _capture_font_sizes() -> void:
	_base_font_sizes.clear()
	for type in _theme.get_font_size_type_list():
		for n in _theme.get_font_size_list(type):
			_base_font_sizes[[type, n]] = _theme.get_font_size(n, type)
	_base_font_sizes[["", "default"]] = _theme.default_font_size


static func _apply_text_scale() -> void:
	for key: Array in _base_font_sizes.keys():
		var px := roundi(int(_base_font_sizes[key]) * _text_scale)
		if key[0] == "":
			_theme.default_font_size = px
		else:
			_theme.set_font_size(key[1], key[0], px)


# --- Fonts ---------------------------------------------------------------------------------------

static func ui_font(weight: int = WGHT_REGULAR) -> Font:
	return _font(UiTokens.FONT_UI, weight)


static func heading_font(weight: int = WGHT_SEMIBOLD) -> Font:
	return _font(UiTokens.FONT_HEADING, weight)


## The display face (quest information, character stats). Swap it in UiTokens.FONT_DISPLAY.
static func display_font(weight: int = UiTokens.FONT_DISPLAY_WEIGHT) -> Font:
	return _font(UiTokens.FONT_DISPLAY, weight)


## The blacksmithing face. Swap it in UiTokens.FONT_SMITHING.
static func smithing_font() -> Font:
	return _font(UiTokens.FONT_SMITHING, WGHT_REGULAR)


## Lights a smithing label's letters (ember colour and a glow) when `lit`, or sets them to ash.
static func light_smithing_label(label: Label, lit: bool) -> void:
	label.add_theme_font_override("font", smithing_font())
	label.add_theme_color_override("font_color", UiTokens.SMITH_TEXT_LIT if lit else UiTokens.SMITH_TEXT_REST)
	label.add_theme_color_override("font_outline_color", UiTokens.SMITH_GLOW if lit else Color(0, 0, 0, 0))
	label.add_theme_constant_override("outline_size", UiTokens.SMITH_GLOW_SIZE if lit else 0)
	label.add_theme_color_override("font_shadow_color", Color(UiTokens.SMITH_GLOW, 0.55) if lit else Color(0, 0, 0, 0.5))
	label.add_theme_constant_override("shadow_outline_size", UiTokens.SMITH_GLOW_SIZE * 2 if lit else 0)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0 if lit else 1)


static func _font(path: String, weight: int) -> Font:
	var key := "%s@%d" % [path, weight]
	if _textures.has(key):
		return _textures[key]
	var base: Font = load(path) if ResourceLoader.exists(path) else null
	if base == null:
		# A missing display font must never break a screen: fall back to the heading face.
		base = load(UiTokens.FONT_HEADING)
	var fv := FontVariation.new()
	fv.base_font = base
	if path == UiTokens.FONT_DISPLAY and ResourceLoader.exists(UiTokens.FONT_HEADING):
		# The display face covers English UI text; anything else it lacks comes from Alegreya.
		fv.fallbacks = [load(UiTokens.FONT_HEADING)]
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	fv.variation_opentype = { tag: weight }
	_textures[key] = fv
	return fv


# --- Textures ------------------------------------------------------------------------------------

## A UI texture by its asset id ("ui_slot_inventory_empty"), from res://assets/ui/<family>/.
## Returns null (and the caller draws a placeholder) when the file is missing.
static func tex(asset_id: String) -> Texture2D:
	if _textures.has(asset_id):
		return _textures[asset_id]
	var found: Texture2D = null
	for family in UiTokens.UI_FAMILIES:
		var path := "%s%s/%s.png" % [UiTokens.UI_DIR, family, asset_id]
		if ResourceLoader.exists(path):
			found = load(path)
			break
	_textures[asset_id] = found
	return found


## A copy of a UI texture resampled to `size` (for small controls whose art is larger than they
## display, such as the checkbox and toggle). Lanczos keeps the painted edge soft.
static func tex_sized(asset_id: String, size: Vector2i) -> Texture2D:
	var key := "%s@%dx%d" % [asset_id, size.x, size.y]
	if _textures.has(key):
		return _textures[key]
	var src := tex(asset_id)
	var out: Texture2D = null
	if src != null:
		var img := src.get_image()
		if img != null:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			out = ImageTexture.create_from_image(img)
	_textures[key] = out
	return out


## Portrait texture for a character: res://assets/portraits/portrait_<id>.png. Characters
## without art yet get a question-mark placeholder (Rascal's for the party, the runt's for
## hostiles), so the slot is never empty. Final art replaces the PNG under the same id.
const PORTRAIT_DIR := "res://assets/portraits/"
const PORTRAIT_FALLBACK_PARTY := "portrait_rascal"
const PORTRAIT_FALLBACK_HOSTILE := "portrait_kobold_runt"


static func portrait(id: String, party: bool = true) -> Texture2D:
	var key := "portrait:%s:%s" % [id, party]
	if _textures.has(key):
		return _textures[key]
	var found: Texture2D = null
	for candidate in [id, PORTRAIT_FALLBACK_PARTY if party else PORTRAIT_FALLBACK_HOSTILE]:
		var path := "%s%s.png" % [PORTRAIT_DIR, candidate]
		if candidate != "" and ResourceLoader.exists(path):
			found = load(path)
			break
	_textures[key] = found
	return found


## Icon art for an item, by convention res://assets/items/item_<id>.png (or _q1 for Quality I
## tools). ItemDef.icon wins when set. Null when there is no art yet; slots draw a placeholder.
static func item_icon(item: ItemDef) -> Texture2D:
	if item == null:
		return null
	if item.icon != null:
		return item.icon
	return item_icon_by_id(String(item.id))


static func item_icon_by_id(id: String) -> Texture2D:
	var key := "item:" + id
	if _textures.has(key):
		return _textures[key]
	var found: Texture2D = null
	for suffix in ["", "_q1"]:
		var path := "%sitem_%s%s.png" % [UiTokens.ITEM_DIR, id, suffix]
		if ResourceLoader.exists(path):
			found = load(path)
			break
	_textures[key] = found
	return found


## Transparent padding around a texture's painted body (left, top, right, bottom), measured from
## its alpha: pixels at least BODY_ALPHA opaque count as body. Empty when the image can't be read.
const BODY_ALPHA := 0.78


static func body_pad(asset_id: String) -> Array:
	var key := "pad:" + asset_id
	if _textures.has(key):
		return _textures[key]
	var out: Array = []
	var texture := tex(asset_id)
	var img: Image = texture.get_image() if texture != null else null
	if img != null:
		if img.is_compressed():
			img = img.duplicate()
			img.decompress()
		var w := img.get_width()
		var h := img.get_height()
		var l := w
		var r := -1
		var top := h
		var b := -1
		for y in h:
			for x in w:
				if img.get_pixel(x, y).a >= BODY_ALPHA:
					l = mini(l, x)
					r = maxi(r, x)
					top = mini(top, y)
					b = maxi(b, y)
		if r >= l and b >= top:
			out = [l, top, w - 1 - r, h - 1 - b]
	_textures[key] = out
	return out


## Padding around a button-like texture's painted rim (left, top, right, bottom). Unlike body_pad,
## it ignores decoration that pokes past the rim: left and right come from the middle row, top and
## bottom from two columns at 35 % and 65 % of the width, so the focused art's corner brackets and
## the selected art's bottom star don't count. Falls back to body_pad.
static func rim_pad(asset_id: String) -> Array:
	var key := "rim:" + asset_id
	if _textures.has(key):
		return _textures[key]
	var out: Array = []
	var img := _image(asset_id)
	if img != null:
		var w := img.get_width()
		var h := img.get_height()
		var row := h / 2
		var l := -1
		var r := -1
		for x in w:
			if img.get_pixel(x, row).a >= BODY_ALPHA:
				if l < 0:
					l = x
				r = x
		var top := h
		var b := -1
		for fx in [0.35, 0.65]:
			var x := int(w * fx)
			for y in h:
				if img.get_pixel(x, y).a >= BODY_ALPHA:
					top = mini(top, y)
					b = maxi(b, y)
		if l >= 0 and b >= top:
			out = [l, top, w - 1 - r, h - 1 - b]
	if out.is_empty():
		out = body_pad(asset_id)
	_textures[key] = out
	return out


## How far (in the overlay's source px) to move overlay art so its painted body is centred on the
## base art's body. The pilot slot overlays sit 2 to 5 px off their bases (pilot finding 2); slots
## draw each overlay shifted by this, scaled to the slot's size. Zero when either can't be read.
static func overlay_offset(overlay_id: String, base_id: String) -> Vector2:
	var key := "off:%s:%s" % [overlay_id, base_id]
	if _textures.has(key):
		return _textures[key]
	var a := body_pad(overlay_id)
	var b := body_pad(base_id)
	var ta := tex(overlay_id)
	var tb := tex(base_id)
	var out := Vector2.ZERO
	if not a.is_empty() and not b.is_empty() and ta != null and tb != null:
		var ca := Vector2((a[0] + ta.get_width() - a[2]) * 0.5, (a[1] + ta.get_height() - a[3]) * 0.5)
		var cb := Vector2((b[0] + tb.get_width() - b[2]) * 0.5, (b[1] + tb.get_height() - b[3]) * 0.5)
		out = cb - ca
	_textures[key] = out
	return out


## A readable, uncompressed copy of a UI texture's image, or null.
static func _image(asset_id: String) -> Image:
	var texture := tex(asset_id)
	var img: Image = texture.get_image() if texture != null else null
	if img == null:
		return null
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	return img


## The keyboard / controller focus ring for a button family, drawn over whichever state shows:
## the family's "<family>_focused" art with its body cut away, leaving the corner brackets and the
## violet glow outside the rim. Its rim maps onto the control's rect like the other states.
## Families without that art get a flat FOCUS_RING outline.
static func focus_ring(family: String, cap: Array) -> StyleBox:
	var id := family + "_focused"
	var key := "ring:" + id
	if _textures.has(key):
		return _textures[key]
	var img := _image(id)
	var pad := rim_pad(id)
	var out: StyleBox
	if img == null or pad.is_empty():
		out = _focus_ring()
	else:
		img = img.duplicate()
		var w := img.get_width()
		var h := img.get_height()
		var clear := Color(0, 0, 0, 0)
		# Everything inside the rim's box goes; what is left sits outside the control's rect.
		for y in range(pad[1], h - pad[3]):
			for x in range(pad[0], w - pad[2]):
				img.set_pixel(x, y, clear)
		var sb := StyleBoxTexture.new()
		sb.texture = ImageTexture.create_from_image(img)
		sb.draw_center = false
		sb.texture_margin_left = pad[0] + cap[0]
		sb.texture_margin_top = pad[1] + cap[1]
		sb.texture_margin_right = pad[2] + cap[2]
		sb.texture_margin_bottom = pad[3] + cap[3]
		sb.expand_margin_left = pad[0]
		sb.expand_margin_top = pad[1]
		sb.expand_margin_right = pad[2]
		sb.expand_margin_bottom = pad[3]
		out = sb
	_textures[key] = out
	return out


## Draws the flat focus outline around `rect` on `ci` (for custom-drawn controls such as slots).
static func draw_focus_ring(ci: CanvasItem, rect: Rect2, radius: float = 8.0) -> void:
	var ring := _focus_ring()
	ring.set_corner_radius_all(int(radius))
	ring.draw(ci.get_canvas_item(), rect)


## The primary "selected" art paints a star across the bottom rim right under the label (pilot
## finding 4). Until the art is re-exported, this copy covers the star with the rim from just left
## of it (same rows), so the selected state reads by its amber body and gold rim alone.
static func _primary_selected_without_star() -> Texture2D:
	var key := "nostar:ui_button_primary_selected"
	if _textures.has(key):
		return _textures[key]
	var img := _image("ui_button_primary_selected")
	var out: Texture2D = null
	if img != null:
		img = img.duplicate()
		var w := img.get_width()
		var h := img.get_height()
		var x0 := int(w * STAR_SPAN[0])
		var x1 := int(w * STAR_SPAN[1])
		var y0 := int(h * STAR_SPAN[2])
		var shift := x1 - x0
		for y in range(y0, h):
			for x in range(x0, x1):
				img.set_pixel(x, y, img.get_pixel(x - shift, y))
		out = ImageTexture.create_from_image(img)
	_textures[key] = out
	return out


## Where the star sits in ui_button_primary_selected (fractions of the canvas: x from, x to, y from).
const STAR_SPAN := [0.39, 0.62, 0.5]


## A nine-slice style box from a texture. `pad` is the transparent glow padding around the painted
## body (left, top, right, bottom), drawn outside the control's rect. `cap` is how much of the body
## stays unstretched at each edge.
static func slice(asset_id: String, pad: Array, cap: Array, content: Array = [],
		texture_override: Texture2D = null) -> StyleBox:
	var texture := texture_override if texture_override != null else tex(asset_id)
	if texture == null:
		return placeholder_box()
	var sb := StyleBoxTexture.new()
	sb.texture = texture
	sb.texture_margin_left = pad[0] + cap[0]
	sb.texture_margin_top = pad[1] + cap[1]
	sb.texture_margin_right = pad[2] + cap[2]
	sb.texture_margin_bottom = pad[3] + cap[3]
	sb.expand_margin_left = pad[0]
	sb.expand_margin_top = pad[1]
	sb.expand_margin_right = pad[2]
	sb.expand_margin_bottom = pad[3]
	var c: Array = content if not content.is_empty() else [cap[0], cap[1] * 0.5, cap[2], cap[3] * 0.5]
	sb.content_margin_left = c[0]
	sb.content_margin_top = c[1]
	sb.content_margin_right = c[2]
	sb.content_margin_bottom = c[3]
	return sb


## Flat stand-in used where an asset is missing, so a gap in the art never breaks a screen.
static func placeholder_box(color: Color = UiTokens.TWILIGHT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = UiTokens.GOLD.darkened(0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(UiTokens.SPACE_M)
	return sb


# --- Theme sections ------------------------------------------------------------------------------

static func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", UiTokens.TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_font_size("font_size", "Label", UiTokens.FONT_BODY)

	for v: Array in [
			["HeadingLabel", heading_font(), UiTokens.FONT_TITLE, UiTokens.TEXT],
			["SectionLabel", heading_font(), UiTokens.FONT_SECTION, UiTokens.GOLD],
			["DenseLabel", ui_font(), UiTokens.FONT_DENSE, UiTokens.TEXT_DIM],
			["InkLabel", ui_font(WGHT_SEMIBOLD), UiTokens.FONT_BODY, UiTokens.TEXT_ON_IVORY],
			["InkDenseLabel", ui_font(), UiTokens.FONT_DENSE, UiTokens.TEXT_ON_IVORY_DIM],
			# Display face: quest titles, character stats, level numbers.
			["DisplayTitle", display_font(), UiTokens.FONT_TITLE, UiTokens.GOLD],
			["DisplayLabel", display_font(), UiTokens.FONT_BODY, UiTokens.TEXT],
			["DisplayInkLabel", display_font(), UiTokens.FONT_BODY, UiTokens.TEXT_ON_IVORY]]:
		t.set_type_variation(v[0], "Label")
		t.set_font("font", v[0], v[1])
		t.set_font_size("font_size", v[0], v[2])
		t.set_color("font_color", v[0], v[3])


static func _button_states(t: Theme, type: String, family: String, pad: Array, cap: Array,
		toggle_selected: bool) -> void:
	# Each state's art paints its rim at slightly different bounds (up to 7 px apart in the pilot
	# art). Measuring every state's own rim and mapping it onto the control's rect keeps the painted
	# body where the control is, and every state shares the content margins derived from `cap`, so
	# neither the button nor its label moves when the state changes. The hand-measured `pad` is
	# only the fallback when a texture can't be read.
	var sb := func(state: String) -> StyleBox:
		var id := "%s_%s" % [family, state]
		var rim := state_pad(family, state)
		var override: Texture2D = null
		if family == "ui_button_primary" and state == "selected":
			override = _primary_selected_without_star()
		return slice(id, rim if not rim.is_empty() else pad, cap, [], override)
	t.set_stylebox("normal", type, sb.call("normal"))
	t.set_stylebox("hover", type, sb.call("hover"))
	t.set_stylebox("disabled", type, sb.call("disabled"))
	t.set_stylebox("focus", type, focus_ring(family, cap))
	# Momentary buttons show the pressed art; toggles (tabs, filters) show "selected" while on.
	var pressed: StyleBox = sb.call("selected" if toggle_selected else "pressed")
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, sb.call("selected") if toggle_selected else pressed)


## The style box for one state of a button family as the theme builds it (previews and tests).
## `state` is one of normal, hover, pressed, selected, disabled, focused.
static func button_state_box(family: String, state: String, cap: Array = [26, 12, 26, 12]) -> StyleBox:
	if state == "focused":
		return focus_ring(family, cap)
	var id := "%s_%s" % [family, state]
	var override: Texture2D = null
	if family == "ui_button_primary" and state == "selected":
		override = _primary_selected_without_star()
	return slice(id, state_pad(family, state), cap, [], override)


## The padding used to map one state's art onto the control rect. Tabs are trapezoids with no
## decoration outside the rim, so their whole painted body counts (body_pad); the other families
## use rim_pad, which skips the selected star and the focus brackets.
static func state_pad(family: String, state: String) -> Array:
	var id := "%s_%s" % [family, state]
	return body_pad(id) if family == "ui_tab" else rim_pad(id)


static func _buttons(t: Theme) -> void:
	var semibold := ui_font(WGHT_SEMIBOLD)
	# Primary: dark navy body with a gold edge. Body measured at 7,13 .. 151,64 of 159x78.
	_button_states(t, "Button", "ui_button_primary", [7, 13, 8, 14], [26, 12, 26, 12], false)
	t.set_font("font", "Button", semibold)
	t.set_font_size("font_size", "Button", UiTokens.FONT_BODY)
	for c in ["font_color", "font_focus_color"]:
		t.set_color(c, "Button", UiTokens.TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", UiTokens.GOLD)
	t.set_color("font_hover_pressed_color", "Button", UiTokens.GOLD)
	t.set_color("font_disabled_color", "Button", UiTokens.TEXT_DISABLED)
	t.set_constant("h_separation", "Button", UiTokens.SPACE_S)

	# Secondary: ivory body, ink text. Body 7,11 .. 150,60 of 157x72.
	t.set_type_variation("SecondaryButton", "Button")
	_button_states(t, "SecondaryButton", "ui_button_secondary", [7, 11, 7, 12], [26, 12, 26, 12], false)
	for c in ["font_color", "font_focus_color", "font_hover_color"]:
		t.set_color(c, "SecondaryButton", UiTokens.INK)
	t.set_color("font_pressed_color", "SecondaryButton", UiTokens.INK)
	t.set_color("font_hover_pressed_color", "SecondaryButton", UiTokens.INK)
	t.set_color("font_disabled_color", "SecondaryButton", Color(UiTokens.INK, 0.5))

	# Toggle variants: the same art, but "selected" while toggled on (filters, mode switches).
	t.set_type_variation("ToggleButton", "Button")
	_button_states(t, "ToggleButton", "ui_button_primary", [7, 13, 8, 14], [26, 12, 26, 12], true)
	t.set_color("font_pressed_color", "ToggleButton", UiTokens.IVORY)
	t.set_color("font_hover_pressed_color", "ToggleButton", UiTokens.IVORY)
	t.set_type_variation("SecondaryToggleButton", "SecondaryButton")
	_button_states(t, "SecondaryToggleButton", "ui_button_secondary", [7, 11, 7, 12], [26, 12, 26, 12], true)

	# Tabs: fixed angled ends (and the star on the left end) never stretch. Body 7,9 .. 149,53.
	t.set_type_variation("TabButton", "Button")
	_button_states(t, "TabButton", "ui_tab", [7, 9, 7, 9], [38, 10, 28, 10], true)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb := t.get_stylebox(state, "TabButton")
		# Text starts after the star painted on the left end.
		sb.content_margin_left = 44
		sb.content_margin_right = 28
	t.set_font_size("font_size", "TabButton", UiTokens.FONT_DENSE + 2)
	# The tab's focused art has no corner brackets, only a glow close to the hover look, so its
	# focus ring is a violet underline under the tab instead.
	var underline := StyleBoxFlat.new()
	underline.draw_center = false
	underline.border_color = UiTokens.FOCUS_RING
	underline.border_width_bottom = 3
	underline.expand_margin_bottom = 5
	underline.expand_margin_left = -12
	underline.expand_margin_right = -12
	t.set_stylebox("focus", "TabButton", underline)

	# Square icon buttons keep their aspect; the slot is sized square by the caller.
	t.set_type_variation("IconButton", "Button")
	_button_states(t, "IconButton", "ui_button_icon", [11, 12, 11, 12], [20, 20, 20, 20], true)


static func _panels(t: Theme) -> void:
	var main := StyleBoxTexture.new()
	main.texture = tex("ui_frame_main_background")
	if main.texture == null:
		t.set_stylebox("panel", "MainFrame", placeholder_box(UiTokens.NIGHT))
	else:
		main.set_texture_margin_all(32)
		main.set_content_margin_all(UiTokens.SPACE_XXL + UiTokens.SPACE_S)
		_inset_wash(main)
		t.set_stylebox("panel", "MainFrame", main)
	t.set_type_variation("MainFrame", "PanelContainer")

	# Compact HUD window: same wash, tighter content margins (vitals, hotbar, combat log).
	var hud := main.duplicate() as StyleBox if main.texture != null else placeholder_box(UiTokens.NIGHT)
	# Clear of the border's 32 px corners.
	hud.content_margin_left = UiTokens.SPACE_XXL
	hud.content_margin_right = UiTokens.SPACE_XXL
	hud.content_margin_top = UiTokens.SPACE_XL
	hud.content_margin_bottom = UiTokens.SPACE_XL
	t.set_stylebox("panel", "HudFrame", hud)
	t.set_type_variation("HudFrame", "PanelContainer")

	var ivory := StyleBoxTexture.new()
	ivory.texture = tex("ui_panel_ivory")
	if ivory.texture == null:
		t.set_stylebox("panel", "IvoryPanel", placeholder_box(UiTokens.IVORY))
	else:
		ivory.set_texture_margin_all(16)
		ivory.set_content_margin_all(UiTokens.SPACE_L + UiTokens.SPACE_XS)
		t.set_stylebox("panel", "IvoryPanel", ivory)
	t.set_type_variation("IvoryPanel", "PanelContainer")
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())


## The gold ink line of ui_frame_main_border sits inside its canvas (about 2-6 px from the left
## and right edges, 12-17 px from the top and 13-20 px from the bottom), but the wash fills its
## whole canvas. Drawn at the same rect, the wash showed outside the line, worst at the top and
## bottom. Negative expand margins pull the wash in so its edge hides under the middle of the line.
const WASH_INSET := [4, 14, 4, 16]


static func _inset_wash(sb: StyleBoxTexture) -> void:
	sb.expand_margin_left = -WASH_INSET[0]
	sb.expand_margin_top = -WASH_INSET[1]
	sb.expand_margin_right = -WASH_INSET[2]
	sb.expand_margin_bottom = -WASH_INSET[3]


## The gold border drawn over a MainFrame (UiFrame draws it after the wash).
static func main_border() -> StyleBox:
	var texture := tex("ui_frame_main_border")
	if texture == null:
		var sb := placeholder_box(Color(0, 0, 0, 0))
		sb.draw_center = false
		return sb
	var b := StyleBoxTexture.new()
	b.texture = texture
	b.set_texture_margin_all(32)
	return b


static func _checks(t: Theme) -> void:
	# Painted art is about 40 px of body inside 54x52; shown at a 28 px body.
	var box := Vector2i(38, 37)
	for type in ["CheckBox"]:
		t.set_icon("checked", type, tex_sized("ui_checkbox_checked", box))
		t.set_icon("unchecked", type, tex_sized("ui_checkbox_unchecked", box))
		t.set_icon("checked_disabled", type, tex_sized("ui_checkbox_disabled", box))
		t.set_icon("unchecked_disabled", type, tex_sized("ui_checkbox_disabled", box))
	# Toggle: track and thumb are one painted piece per state in the pilot (see the report).
	var sw := Vector2i(72, 41)
	t.set_icon("checked", "CheckButton", tex_sized("ui_toggle_on", sw))
	t.set_icon("unchecked", "CheckButton", tex_sized("ui_toggle_off", sw))
	t.set_icon("checked_disabled", "CheckButton", tex_sized("ui_toggle_on", sw))
	t.set_icon("unchecked_disabled", "CheckButton", tex_sized("ui_toggle_off", sw))
	for type in ["CheckBox", "CheckButton"]:
		var empty := StyleBoxEmpty.new()
		empty.set_content_margin_all(UiTokens.SPACE_XS)
		for s in ["normal", "disabled"]:
			t.set_stylebox(s, type, empty)
		# Hover and pressed get a faint mist wash, so the six states stay distinct even though the
		# painted box only has checked / unchecked / disabled art.
		var wash := StyleBoxFlat.new()
		wash.bg_color = Color(UiTokens.MIST, 0.1)
		wash.set_corner_radius_all(6)
		wash.set_content_margin_all(UiTokens.SPACE_XS)
		var wash_down := wash.duplicate() as StyleBoxFlat
		wash_down.bg_color = Color(UiTokens.MIST, 0.18)
		# "pressed" is also the checked state of these toggles, so it stays clear; the icon shows it.
		t.set_stylebox("hover", type, wash)
		t.set_stylebox("pressed", type, empty)
		t.set_stylebox("hover_pressed", type, wash_down)
		t.set_stylebox("focus", type, _focus_ring())
		t.set_font("font", type, ui_font())
		t.set_font_size("font_size", type, UiTokens.FONT_BODY)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, type, UiTokens.TEXT)
		t.set_color("font_disabled_color", type, UiTokens.TEXT_DISABLED)
		t.set_constant("h_separation", type, UiTokens.SPACE_S)


## Static focus outline (no glow animation, so it also serves reduced-effects mode).
static func _focus_ring() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = UiTokens.FOCUS_RING
	f.set_border_width_all(UiTokens.FOCUS_RING_WIDTH)
	f.set_corner_radius_all(6)
	f.set_expand_margin_all(2)
	return f


static func _misc(t: Theme) -> void:
	# Tooltips: ivory card, ink text.
	var tip := StyleBoxTexture.new()
	tip.texture = tex("ui_panel_ivory")
	if tip.texture != null:
		tip.set_texture_margin_all(16)
		tip.set_content_margin_all(UiTokens.SPACE_M + UiTokens.SPACE_XS)
		t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", UiTokens.TEXT_ON_IVORY)
	t.set_font_size("font_size", "TooltipLabel", UiTokens.FONT_DENSE + 2)

	# Tooltips use the display face (Lanternwood) everywhere: themed controls and plain ones.
	t.set_font("font", "TooltipLabel", display_font())
	var fallback_theme := ThemeDB.get_default_theme()
	if fallback_theme != null:
		fallback_theme.set_font("font", "TooltipLabel", display_font())
		fallback_theme.set_font_size("font_size", "TooltipLabel", UiTokens.FONT_DENSE)
		fallback_theme.set_color("font_color", "TooltipLabel", UiTokens.TEXT_ON_IVORY)
		if tip.texture != null:
			fallback_theme.set_stylebox("panel", "TooltipPanel", tip)

	_sliders(t)

	# Search box.
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(UiTokens.NIGHT, 0.85)
	edit.border_color = Color(UiTokens.GOLD, 0.55)
	edit.set_border_width_all(1)
	edit.set_corner_radius_all(6)
	edit.content_margin_left = UiTokens.SPACE_M
	edit.content_margin_right = UiTokens.SPACE_M
	edit.content_margin_top = UiTokens.SPACE_XS + 2
	edit.content_margin_bottom = UiTokens.SPACE_XS + 2
	t.set_stylebox("normal", "LineEdit", edit)
	var edit_focus := _focus_ring()
	t.set_stylebox("focus", "LineEdit", edit_focus)
	var edit_off := edit.duplicate() as StyleBoxFlat
	edit_off.bg_color = Color(UiTokens.NIGHT, 0.5)
	edit_off.border_color = Color(UiTokens.MIST, 0.3)
	t.set_stylebox("read_only", "LineEdit", edit_off)
	t.set_color("font_uneditable_color", "LineEdit", UiTokens.TEXT_DISABLED)
	t.set_color("font_color", "LineEdit", UiTokens.TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(UiTokens.TEXT_DIM, 0.7))
	t.set_color("caret_color", "LineEdit", UiTokens.GOLD)
	t.set_font_size("font_size", "LineEdit", UiTokens.FONT_DENSE + 2)

	# Thin scroll bars in the night palette.
	for type in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(UiTokens.NIGHT, 0.6)
		track.set_corner_radius_all(4)
		track.set_content_margin_all(3)
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(UiTokens.MIST, 0.55)
		grab.set_corner_radius_all(4)
		var grab_hi := grab.duplicate() as StyleBoxFlat
		grab_hi.bg_color = UiTokens.GOLD
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("grabber", type, grab)
		t.set_stylebox("grabber_highlight", type, grab_hi)
		t.set_stylebox("grabber_pressed", type, grab_hi)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())

	t.set_constant("separation", "VBoxContainer", UiTokens.SPACE_M)
	t.set_constant("separation", "HBoxContainer", UiTokens.SPACE_M)
	t.set_constant("h_separation", "GridContainer", UiTokens.SPACE_S)
	t.set_constant("v_separation", "GridContainer", UiTokens.SPACE_S)
	t.set_constant("h_separation", "HFlowContainer", UiTokens.SPACE_S)
	t.set_constant("v_separation", "HFlowContainer", UiTokens.SPACE_S)


## Sliders (sound settings): a dark inset track with a thin gold rim, the filled part in the mana
## blue under a gold edge, and a gold diamond grabber. Painted art replaces each piece when it
## exists (ui_slider_track, ui_slider_fill, ui_slider_grabber, ui_slider_grabber_hover; see
## asset-lists/hud-rework-assets.md); until then these are drawn in code.
static func _sliders(t: Theme) -> void:
	var track_tex := tex("ui_slider_track")
	var track: StyleBox
	if track_tex != null:
		var st := StyleBoxTexture.new()
		st.texture = track_tex
		st.set_texture_margin_all(8)
		track = st
	else:
		var sf := StyleBoxFlat.new()
		sf.bg_color = Color(UiTokens.NIGHT, 0.95)
		sf.border_color = Color(UiTokens.GOLD, 0.55)
		sf.set_border_width_all(1)
		sf.set_corner_radius_all(5)
		track = sf
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill_tex := tex("ui_slider_fill")
	var fill: StyleBox
	if fill_tex != null:
		var ft := StyleBoxTexture.new()
		ft.texture = fill_tex
		ft.set_texture_margin_all(8)
		fill = ft
	else:
		var ff := StyleBoxFlat.new()
		ff.bg_color = UiTokens.MANA
		ff.border_color = UiTokens.GOLD
		ff.set_border_width_all(1)
		ff.set_corner_radius_all(5)
		fill = ff
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	var fill_hi := fill.duplicate() as StyleBox
	if fill_hi is StyleBoxFlat:
		(fill_hi as StyleBoxFlat).bg_color = UiTokens.MANA.lightened(0.15)
	var grab := tex("ui_slider_grabber")
	if grab == null:
		grab = _diamond(26, UiTokens.GOLD, UiTokens.NIGHT)
	var grab_hi := tex("ui_slider_grabber_hover")
	if grab_hi == null:
		grab_hi = _diamond(26, UiTokens.GOLD.lightened(0.3), UiTokens.NIGHT)
	for type in ["HSlider"]:
		t.set_stylebox("slider", type, track)
		t.set_stylebox("grabber_area", type, fill)
		t.set_stylebox("grabber_area_highlight", type, fill_hi)
		t.set_icon("grabber", type, grab)
		t.set_icon("grabber_highlight", type, grab_hi)
		t.set_icon("grabber_disabled", type, _diamond(26, UiTokens.TEXT_DISABLED, UiTokens.NIGHT))
		t.set_constant("center_grabber", type, 1)
		t.set_stylebox("focus", type, _focus_ring())


## A filled diamond with a dark outline and a light inner bevel, `size` px square (slider grabber).
static func _diamond(size: int, fill: Color, outline: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) * 0.5
	for y in size:
		for x in size:
			var d := absf(x - c) + absf(y - c)
			var r := c
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := outline
			if d < r - 2.0:
				col = fill
				# Upper-left facet lighter, lower-right darker.
				if (x - c) + (y - c) < 0.0:
					col = fill.lightened(0.25)
				else:
					col = fill.darkened(0.12)
			if d < r * 0.28:
				col = Color.WHITE.lerp(fill, 0.35)
			col.a *= a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


# --- HUD messages (F5) ---------------------------------------------------------------------------

## One style each for prompts, hints, the controls line and alerts: live text in the UI face on a
## translucent night pill (HudMessage), so they read over any part of the world.
static func _hud_text(t: Theme) -> void:
	for v: Array in [
			["HudPrompt", display_font(), UiTokens.FONT_BODY, UiTokens.HUD_PROMPT],
			["HudHint", ui_font(WGHT_SEMIBOLD), UiTokens.FONT_BODY, UiTokens.HUD_HINT],
			["HudControls", ui_font(), UiTokens.FONT_DENSE, UiTokens.HUD_CONTROLS],
			["HudAlert", ui_font(WGHT_BOLD), UiTokens.FONT_SECTION, UiTokens.ALERT_DANGER]]:
		t.set_type_variation(v[0], "Label")
		t.set_font("font", v[0], v[1])
		t.set_font_size("font_size", v[0], v[2])
		t.set_color("font_color", v[0], v[3])
		t.set_color("font_outline_color", v[0], Color(UiTokens.NIGHT, 0.9))
		t.set_constant("outline_size", v[0], 3)
	var pill := StyleBoxFlat.new()
	pill.bg_color = UiTokens.HUD_MESSAGE_BACKING
	pill.border_color = Color(UiTokens.GOLD, 0.35)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(10)
	pill.content_margin_left = UiTokens.SPACE_L
	pill.content_margin_right = UiTokens.SPACE_L
	pill.content_margin_top = UiTokens.SPACE_XS
	pill.content_margin_bottom = UiTokens.SPACE_XS + 2
	t.set_type_variation("HudMessage", "PanelContainer")
	t.set_stylebox("panel", "HudMessage", pill)
	var alert := pill.duplicate() as StyleBoxFlat
	alert.border_color = UiTokens.ALERT_DANGER
	alert.set_border_width_all(2)
	alert.content_margin_left = UiTokens.SPACE_XL
	alert.content_margin_right = UiTokens.SPACE_XL
	alert.content_margin_top = UiTokens.SPACE_S
	alert.content_margin_bottom = UiTokens.SPACE_S
	t.set_type_variation("HudAlertPanel", "PanelContainer")
	t.set_stylebox("panel", "HudAlertPanel", alert)
