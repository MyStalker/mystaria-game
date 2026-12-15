class_name CraftItemArt
extends Control
## The right third of the crafting page: the finished item, large, over its own optional
## atmospheric A05 wash (kept separate from the item art, as approved). The F family (crafted
## item illustrations) has no art yet, so this shows the item's inventory icon (or its initials
## disc) on an ivory slot backing at up to 2x, with a plain "illustration to come" caption.
## When F art arrives it drops in as assets/items/item_<id>_art.png and is used at full size.

var item_id: StringName = &""
var title := ""
var makes := 0

var _wash: TextureRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiTokens.CRAFT_ART_ICON * 0.9, UiTokens.CRAFT_ART_ICON)
	resized.connect(queue_redraw)
	_wash = CraftSkin.wash(0.7)
	add_child(_wash)


func show_item(p_item_id: StringName, p_title: String, p_makes: int) -> void:
	item_id = p_item_id
	title = p_title
	makes = p_makes
	_wash.visible = item_id != &""
	queue_redraw()


## Dedicated F-family illustration for the item, or null while it has none.
func illustration() -> Texture2D:
	var path := "%sitem_%s_art.png" % [UiTokens.ITEM_DIR, String(item_id)]
	return load(path) if item_id != &"" and ResourceLoader.exists(path) else null


func _draw() -> void:
	if item_id == &"":
		return
	var art := illustration()
	var side := minf(minf(size.x * 0.78, size.y * 0.62), UiTokens.CRAFT_ART_ICON)
	var c := Vector2(size.x * 0.5, size.y * 0.42)
	var rect := Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
	if art != null:
		draw_texture_rect(art, rect, false)
	else:
		var base := UiTheme.tex("ui_slot_inventory_occupied")
		if base != null:
			draw_texture_rect(base, rect, false)
		else:
			draw_rect(rect, Color(UiTokens.MIST, 0.9))
		# The icon source is 80 px: shown at no more than 2x so it stays crisp.
		var icon_side := minf(side * 0.8, UiTokens.ITEM_ICON.x * 2.0)
		CraftSkin.draw_item(self, Rect2(c - Vector2(icon_side, icon_side) * 0.5, Vector2(icon_side, icon_side)), item_id)
	var font := UiTheme.heading_font()
	var y := rect.end.y + UiTokens.SPACE_XL + UiTokens.FONT_SECTION
	var line := title if makes <= 1 else "%s (makes %d)" % [title, makes]
	# The caption sits on busy backdrop paint, so it gets its own shaded band to stay legible.
	var band_h := UiTokens.FONT_SECTION + UiTokens.SPACE_M * 2 + (UiTokens.FONT_DENSE + UiTokens.SPACE_S if art == null else 0)
	var band := Rect2(size.x * 0.06, y - UiTokens.FONT_SECTION - UiTokens.SPACE_M, size.x * 0.88, band_h)
	draw_rect(band, UiTokens.CRAFT_SHADE)
	draw_string(font, Vector2(band.position.x, y), line, HORIZONTAL_ALIGNMENT_CENTER, band.size.x, UiTokens.FONT_SECTION, UiTokens.IVORY)
	if art == null:
		draw_string(UiTheme.ui_font(), Vector2(band.position.x, y + UiTokens.FONT_DENSE + UiTokens.SPACE_S), "Illustration to come",
				HORIZONTAL_ALIGNMENT_CENTER, band.size.x, UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
