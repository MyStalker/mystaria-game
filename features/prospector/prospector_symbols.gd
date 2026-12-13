class_name ProspectorSymbols
extends Node2D
## Small symbols over Rascal's head, one per ore type the last prospector scan picked up
## (up to MAX_SYMBOLS, in rows of ROW_LENGTH). They hold for a moment, then fade away.
##
## Each symbol uses the ore item's icon art (UiTheme.item_icon: `icon`, else assets/items) if it
## has one; otherwise a placeholder badge in the
## item's colour with its initial. Adding an ore needs no change here.

const MAX_SYMBOLS := 9
## Badge letters that would otherwise clash (Trufula and Tungsten both start with T). W is
## tungsten's chemical symbol (wolfram).
const LETTER_OVERRIDES := {&"tungsten_ore": "W"}
const ROW_LENGTH := 5
## Seconds fully visible, then seconds to fade out.
const HOLD_TIME := 2.5
const FADE_TIME := 1.0
const RADIUS := 7.0
const SPACING := 18.0
## Height above Rascal's feet (his origin) for the bottom row.
const HEAD_OFFSET := 50.0

var rascal: Node2D
## Terrain ids currently shown.
var shown: Array[StringName] = []
var _age := INF


func _ready() -> void:
	z_index = 20
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # 80 px icons drawn at 14 px


## Shows one symbol per type (replacing any shown). An empty list clears them.
func show_types(ids: Array[StringName]) -> void:
	shown = ids.slice(0, MAX_SYMBOLS)
	_age = 0.0
	queue_redraw()


## 1 while holding, falling to 0 over the fade.
func opacity() -> float:
	if shown.is_empty():
		return 0.0
	return 1.0 - clampf((_age - HOLD_TIME) / FADE_TIME, 0.0, 1.0)


func _process(delta: float) -> void:
	if rascal != null:
		global_position = rascal.global_position
	if shown.is_empty():
		return
	_age += delta
	if _age > HOLD_TIME + FADE_TIME:
		shown.clear()
	queue_redraw()


## Centre of symbol `i` relative to Rascal: rows of ROW_LENGTH, filled bottom row first, each
## row centred over his head.
static func symbol_offset(i: int, count: int) -> Vector2:
	var rows := ceili(float(count) / ROW_LENGTH)
	var row := i / ROW_LENGTH
	var in_row := mini(ROW_LENGTH, count - row * ROW_LENGTH)
	var col := i % ROW_LENGTH
	var x := (col - (in_row - 1) * 0.5) * SPACING
	var y := -HEAD_OFFSET - (rows - 1 - row) * SPACING
	return Vector2(x, y)


func _draw() -> void:
	var a := opacity()
	if a <= 0.0:
		return
	var font := ThemeDB.fallback_font
	for i in shown.size():
		var p := symbol_offset(i, shown.size())
		var item := Defs.terrain(shown[i]).drop_item
		var color := item.placeholder_color if item != null else Color.WHITE
		draw_circle(p + Vector2(1, 2), RADIUS + 1.5, Color(0, 0, 0, 0.45 * a))
		var icon := UiTheme.item_icon(item) if item != null else null
		if icon != null:
			var size := Vector2(RADIUS, RADIUS) * 2.0
			draw_texture_rect(icon, Rect2(p - size * 0.5, size), false, Color(1, 1, 1, a))
			continue
		draw_circle(p, RADIUS + 1.5, Color(1, 1, 1, 0.9 * a))
		draw_circle(p, RADIUS, Color(color, a))
		var letter := badge_letter(item, shown[i])
		var ink := Color.BLACK if color.get_luminance() > 0.5 else Color.WHITE
		var fs := 10
		var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, p + Vector2(-w * 0.5, fs * 0.35), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, a))


## The placeholder badge letter for an ore item (first letter of its name unless overridden).
static func badge_letter(item: ItemDef, fallback_id: Variant = "") -> String:
	if item != null and LETTER_OVERRIDES.has(item.id):
		return LETTER_OVERRIDES[item.id]
	return (item.display_name if item != null else String(fallback_id)).substr(0, 1).to_upper()
