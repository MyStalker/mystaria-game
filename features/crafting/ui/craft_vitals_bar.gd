class_name CraftVitalsBar
extends HBoxContainer
## Mana and working stamina on the crafting footer (S08): two separately labelled painted bars
## (UiResourceBar: blue mana with its spiral icon, green working stamina) with current / max
## numbers. Shown all through crafting. Crafting actions spend working stamina, which refills by
## itself between steps; when it runs out they spend real mana (BLACKSMITHING_DESIGN.md 7).

var session: CraftSession
var mana_bar: UiResourceBar
var stamina_bar: UiResourceBar


func _init() -> void:
	add_theme_constant_override("separation", UiTokens.SPACE_XL)
	mouse_filter = Control.MOUSE_FILTER_PASS
	mana_bar = _pair("Mana", &"mana", "icon_resource_mana",
		"Mana\nSpent by transmutation, and by crafting actions once working stamina runs out.")
	stamina_bar = _pair("Working stamina", &"working_stamina", "icon_resource_working_stamina",
		"Working stamina\nCrafting actions spend it first. It refills by itself between steps.")


func _pair(text: String, kind: StringName, icon_id: String, tip: String) -> UiResourceBar:
	var col := CraftSkin.vbox(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var head := CraftSkin.hbox(UiTokens.SPACE_S)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	var icon := TextureRect.new()
	icon.texture = UiTheme.tex(icon_id)
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var l := CraftSkin.label(text, "CraftDim")
	l.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(l)
	var bar := UiResourceBar.new()
	bar.kind = kind
	bar.custom_minimum_size = UiTokens.CRAFT_BAR_SIZE
	bar.tooltip_text = tip
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(bar)
	return bar


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if session == null:
		return
	mana_bar.max_value = maxf(session.vitals.max_mana(), 1.0)
	mana_bar.value = session.vitals.mana()
	mana_bar.value_text = "%d / %d" % [roundi(session.vitals.mana()), roundi(session.vitals.max_mana())]
	var cap := session.stamina.capacity()
	stamina_bar.max_value = maxf(cap, 0.001)
	stamina_bar.value = session.stamina.current
	stamina_bar.value_text = "%d / %d" % [roundi(session.stamina.current), roundi(cap)]
