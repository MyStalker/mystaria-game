extends PanelContainer
## Structural warnings at the top centre of the HUD:
## - red "CAVE-IN!" with the seconds left while Rascal is under (or right beside) a roof that is
##   about to fall;
## - orange "Cave-in nearby" while a roof is coming down somewhere else in the cave;
## - amber "Unstable roof" while Rascal stands on or next to unstable ground with no cave-in yet.
## Hidden when there is nothing to warn about. Short hints go to the HUD's shared hint line.
## Polls StructureFeature each frame.

const DANGER := Color(1.0, 0.33, 0.28)
const NEARBY := Color(1.0, 0.6, 0.3)
const CAUTION := Color(1.0, 0.82, 0.4)

var feature: Node
var hud: Hud

var _danger: Label
var _style: StyleBoxFlat
var _last_hint := ""
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = Hud.panel_style(Color(0.1, 0.03, 0.03, 0.85), 8)
	_style.set_border_width_all(2)
	add_theme_stylebox_override("panel", _style)
	_danger = Hud.make_label("", 20, DANGER)
	_danger.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_danger)
	visible = false


func show_hint(text: String, seconds: float = 2.0) -> void:
	_last_hint = text
	if hud != null:
		hud.show_hint(text, seconds)


## The structure hint showing now, or "".
func hint_text() -> String:
	return _last_hint if hud != null and hud.hint_text() == _last_hint else ""


## The warning showing now ("" when there is none).
func danger_text() -> String:
	return _danger.text if visible else ""


func _process(delta: float) -> void:
	if feature == null:
		return
	_pulse += delta
	var t: float = feature.danger_seconds()
	var color := DANGER
	var text := ""
	if t >= 0.0:
		text = "CAVE-IN!  Get clear or brace it: %.1f s" % t
	else:
		var other: float = feature.nearest_collapse_seconds()
		if other >= 0.0:
			text = "Cave-in nearby: %.1f s" % other
			color = NEARBY
		elif feature.on_unstable_ground():
			text = "Unstable roof here: place a support before digging further"
			color = CAUTION
	visible = not text.is_empty()
	if not visible:
		return
	_danger.text = text
	_danger.add_theme_font_size_override("font_size", 20 if color == DANGER else 15)
	# The cave-in warning pulses; the calmer ones hold steady.
	var glow := 0.65 + 0.35 * absf(sin(_pulse * 7.0)) if color == DANGER else 1.0
	_danger.add_theme_color_override("font_color", Color(color, 1.0).lerp(Color.WHITE, 0.25 * (glow - 0.65)))
	_style.border_color = Color(color, glow)
