class_name UiCombatLog
extends UiFrame
## The combat log's own window (Stalker, 2026-12-12): a HUD frame with a title bar (d20 mark, title
## in the display face, the current round, a collapse button), a gold rule with a star, and an
## inset scroll well holding the entries.
##
## Entries arrive as the plain lines the Encounter writes. format_line() turns each into BBCode:
## combatant names are underlined (party names in mist, hostiles in rose), the final result of every
## d20 check is bold gold, hits / misses / criticals / final damage stand out, and "Round N." lines
## become centred round dividers. log_text() keeps the plain lines for tests and debugging.

const WINDOW_SIZE := Vector2(460, 320)
const COLLAPSED_HEIGHT := 72.0

const NAME_PARTY := Color("bcd7f2")
const NAME_HOSTILE := Color("f0a5ae")
const RESULT := UiTokens.GOLD
const HIT := Color("9fdc9a")
const MISS := Color("c9a3a8")
const DAMAGE := UiTokens.WARNING
const CRIT := UiTokens.SHIMMER

var _title: Label
var _round: Label
var _collapse: Button
var _body: Control
var _text: RichTextLabel
var _lines: PackedStringArray = []
var _collapsed := false
## Combatant names -> name colour, refreshed by the owner before lines are added.
var names: Dictionary = {}


func _init() -> void:
	super(true)
	name = "CombatLog"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	add_child(col)

	# Title bar.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", UiTokens.SPACE_S)
	col.add_child(bar)
	var d20 := UiTheme.tex("icon_log_d20")
	if d20 != null:
		var icon := TextureRect.new()
		icon.texture = d20
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(icon)
	_title = Label.new()
	_title.name = "Title"
	_title.text = "Combat Log"
	_title.add_theme_font_override("font", UiTheme.display_font())
	_title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	_title.add_theme_color_override("font_color", UiTokens.GOLD)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("outline_size", 3)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_title)
	_round = Label.new()
	_round.name = "Round"
	_round.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	_round.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	_round.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	_round.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_round.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_round)
	_collapse = Button.new()
	_collapse.name = "Collapse"
	_collapse.flat = true
	_collapse.focus_mode = Control.FOCUS_NONE
	_collapse.custom_minimum_size = Vector2(30, 30)
	_collapse.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	_collapse.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	_collapse.add_theme_color_override("font_hover_color", UiTokens.GOLD)
	_collapse.tooltip_text = "Collapse the combat log"
	_collapse.pressed.connect(func() -> void: set_collapsed(not _collapsed))
	bar.add_child(_collapse)

	# Body: gold rule, then the inset well.
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)
	_body.add_child(_rule())
	var well := PanelContainer.new()
	well.name = "Well"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTokens.NIGHT, 0.62)
	sb.border_color = Color(UiTokens.GOLD, 0.28)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = UiTokens.SPACE_M
	sb.content_margin_right = UiTokens.SPACE_S
	sb.content_margin_top = UiTokens.SPACE_S
	sb.content_margin_bottom = UiTokens.SPACE_S
	well.add_theme_stylebox_override("panel", sb)
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(well)
	_text = RichTextLabel.new()
	_text.name = "Entries"
	_text.bbcode_enabled = true
	_text.scroll_following = true
	_text.selection_enabled = false
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_override("normal_font", UiTheme.ui_font())
	_text.add_theme_font_override("bold_font", UiTheme.ui_font(700))
	_text.add_theme_font_size_override("normal_font_size", UiTokens.FONT_DENSE)
	_text.add_theme_font_size_override("bold_font_size", UiTokens.FONT_DENSE)
	_text.add_theme_color_override("default_color", UiTokens.TEXT)
	_text.add_theme_constant_override("paragraph_separation", 5)
	_text.add_theme_constant_override("line_separation", 1)
	_text.mouse_filter = Control.MOUSE_FILTER_PASS
	well.add_child(_text)
	set_round(0)
	_sync_collapse()


## Thin gold line with a small star in the middle.
func _rule() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		if i == 1:
			var star := TextureRect.new()
			star.texture = UiTheme.tex("ui_ornament_star_small")
			star.custom_minimum_size = Vector2(14, 14)
			star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			star.modulate = Color(1, 1, 1, 0.85)
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(star)
			continue
		var line := ColorRect.new()
		line.color = Color(UiTokens.GOLD, 0.45)
		line.custom_minimum_size = Vector2(0, 1)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
	return row


func set_round(n: int) -> void:
	_round.text = "" if n <= 0 else "Round %d" % n


func set_collapsed(v: bool) -> void:
	_collapsed = v
	_sync_collapse()


func is_collapsed() -> bool:
	return _collapsed


func _sync_collapse() -> void:
	_body.visible = not _collapsed
	_collapse.text = "+" if _collapsed else "–"
	_collapse.tooltip_text = "Expand the combat log" if _collapsed else "Collapse the combat log"
	offset_top = offset_bottom - (COLLAPSED_HEIGHT if _collapsed else WINDOW_SIZE.y)


func add_line(text: String) -> void:
	if text == "":
		return
	_lines.append(text)
	_text.append_text(format_line(text, names) + "\n")


func clear() -> void:
	_lines.clear()
	_text.clear()
	set_round(0)


func log_text() -> String:
	return "\n".join(_lines)


static func _hex(c: Color) -> String:
	return "#" + c.to_html(false)


static func _b(s: String, c: Color) -> String:
	return "[b][color=%s]%s[/color][/b]" % [_hex(c), s]


## Plain Encounter line -> BBCode. `p_names`: name -> colour (longest names are matched first, so
## "Kobold runt 12" never matches as "Kobold runt 1").
static func format_line(text: String, p_names: Dictionary = {}) -> String:
	var round_re := RegEx.create_from_string("^Round (\\d+)\\.$")
	var m := round_re.search(text)
	if m != null:
		return "[center][color=%s]───  [b]Round %s[/b]  ───[/color][/center]" % [_hex(Color(UiTokens.GOLD, 0.9)), m.get_string(1)]
	var s := text.replace("[", "[lb]")
	# Names -> placeholders first, so later number patterns never touch digits inside a name.
	var keys: Array = p_names.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var tokens: Array[String] = []
	for k: String in keys:
		if k == "" or not s.contains(k):
			continue
		var tok := "\u0001%d\u0002" % tokens.size()
		tokens.append("[u][color=%s]%s[/color][/u]" % [_hex(p_names[k]), k.replace("[", "[lb]")])
		s = s.replace(k, tok)
	# Final result of a d20 check against a target: "= 15 vs 12", "= 14 vs DC 12".
	s = _sub(s, "= (\\d+) vs (DC )?(\\d+)", func(r: RegExMatch) -> String:
		return "= %s vs %s%s" % [_b(r.get_string(1), RESULT), r.get_string(2), r.get_string(3)])
	# Initiative totals (line ends with the total).
	s = _sub(s, "(initiative: .*= )(\\d+)$", func(r: RegExMatch) -> String:
		return r.get_string(1) + _b(r.get_string(2), RESULT))
	# Critical confirmation total: "confirm d20 13 + 2 = 15: CRITICAL".
	s = _sub(s, "(confirm d20 \\d+ [+−] \\d+ = )(\\d+)", func(r: RegExMatch) -> String:
		return r.get_string(1) + _b(r.get_string(2), RESULT))
	# Final damage.
	s = _sub(s, "(\\d+)( damage)", func(r: RegExMatch) -> String:
		return _b(r.get_string(1), DAMAGE) + r.get_string(2))
	# Outcomes.
	s = _sub(s, ": (hit)\\b", func(r: RegExMatch) -> String: return ": " + _b("hit", HIT))
	s = _sub(s, ": (miss)\\.", func(r: RegExMatch) -> String: return ": " + _b("miss", MISS) + ".")
	s = _sub(s, "\\bCRITICAL\\b", func(r: RegExMatch) -> String: return _b("CRITICAL", CRIT))
	s = _sub(s, "natural (1|20)\\b", func(r: RegExMatch) -> String: return _b(r.get_string(0), CRIT))
	s = _sub(s, "is (incapacitated|killed|knocked out|captured)", func(r: RegExMatch) -> String:
		return "is " + _b(r.get_string(1), DAMAGE))
	s = _sub(s, "^(Victory|Defeated|Escaped|Combat ended)\\.$", func(r: RegExMatch) -> String:
		return _b(r.get_string(0), RESULT))
	s = _sub(s, "^\\+(\\d+) XP", func(r: RegExMatch) -> String: return _b("+%s XP" % r.get_string(1), RESULT))
	for i in tokens.size():
		s = s.replace("\u0001%d\u0002" % i, tokens[i])
	return s


static func _sub(s: String, pattern: String, f: Callable) -> String:
	var re := RegEx.create_from_string(pattern)
	var out := ""
	var at := 0
	for r in re.search_all(s):
		out += s.substr(at, r.get_start() - at) + f.call(r)
		at = r.get_end()
	return out + s.substr(at)
