class_name CraftVitalsBar
extends Control
## Mana with the working stamina pool drawn as a thin second bar over it, shown while crafting
## (BLACKSMITHING_DESIGN.md section 7).

var session: CraftSession


func _init() -> void:
	custom_minimum_size = Vector2(300, 30)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "Mana (blue) and working stamina (pale strip). Crafting actions spend stamina, which refills by itself. When it runs out they spend real mana."


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if session == null:
		return
	var font := get_theme_default_font()
	var bar := Rect2(0, 12, size.x, 14)
	draw_rect(bar, Color(0.05, 0.06, 0.1))
	var mana_share := clampf(session.vitals.mana() / maxf(session.vitals.max_mana(), 1.0), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * mana_share, bar.size.y)), Color(0.25, 0.45, 0.95))
	var cap := session.stamina.capacity()
	var cap_share := clampf(cap / maxf(session.vitals.max_mana(), 1.0), 0.0, 1.0)
	var stamina_share := clampf(session.stamina.current / maxf(cap, 0.001), 0.0, 1.0)
	var strip := Rect2(0, 20, bar.size.x * cap_share, 6)
	draw_rect(strip, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(strip.position, Vector2(strip.size.x * stamina_share, strip.size.y)), Color(0.8, 0.95, 1.0))
	draw_rect(bar, Color(1, 1, 1, 0.35), false, 1.0)
	draw_string(font, Vector2(0, 9), "Mana %d / %d    Working stamina %d / %d" % [
		roundi(session.vitals.mana()), roundi(session.vitals.max_mana()), roundi(session.stamina.current), roundi(cap)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.88, 0.95))
