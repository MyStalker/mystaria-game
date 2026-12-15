class_name CombatantFootBars
extends Node2D
## v05 painted HUD (checkpoint 3): during tactical combat every visible combatant, Rascal included,
## has small remaining-HP and Mana bars just below its feet, drawn in world space so they sit on
## the floor and follow the camera's zoom. Status buildup is a thin strip of its own under the Mana
## bar (never over the HP fill) with its icon just right of the bars (the overhead enemy HP bar gives way while these show: EnemyActor.underfoot).
##
## Nothing is drawn through fog: a combatant whose body is hidden (fog, group hidden_when_unseen)
## or whose cell Rascal can't see gets no bars. Down for good (dead) or captured: no bars. A
## combatant with no Mana value (max MP 0) shows an empty Mana track, never a made-up number.
##
## Lines are kept one screen pixel thin at any zoom; sizes are UiTokens.FOOT_BAR_*.

var feature: CombatFeature
## Combatants drawn last frame, with where and what: [{ combatant, feet, hp, mp, has_mana }].
var _entries: Array[Dictionary] = []
var _t := 0.0


func _init() -> void:
	name = "CombatantFootBars"
	# Above the bodies (z 2) and the tactical overlay, under the sword flash (z 5).
	z_index = 4


## What was drawn last frame (tests and captures read it).
func entries() -> Array[Dictionary]:
	return _entries


## The combatants that have bars now.
func drawn_combatants() -> Array:
	return _entries.map(func(e: Dictionary) -> Combatant: return e.combatant)


func _process(delta: float) -> void:
	_t += delta
	_entries = _collect()
	# The overhead bar on enemy bodies gives way to these while they fight.
	if feature != null:
		for a: EnemyActor in feature.enemies:
			if is_instance_valid(a):
				a.underfoot = feature.in_combat and feature.encounter != null \
						and feature.encounter.combatants.has(a.combatant)
	queue_redraw()


func _collect() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if feature == null or not feature.in_combat or feature.encounter == null:
		return out
	for c: Combatant in feature.encounter.combatants:
		if c.state == Combatant.State.DEAD or c.state == Combatant.State.CAPTURED:
			continue
		var feet := Vector2.ZERO
		if c.is_player:
			var r := feature.context.rascal
			if r == null or not r.is_visible_in_tree():
				continue
			feet = r.global_position
		else:
			var a := feature.actor_for(c)
			# Hidden by fog (the visibility feature hides unseen bodies) or out of sight: no bars.
			if a == null or not a.is_visible_in_tree() or not feature._is_cell_visible(c.cell):
				continue
			feet = a.global_position + Vector2(0, EnemyActor.FEET_Y * c.footprint)
		var pool := c.pool
		var max_mp := pool.get_max_mp()
		out.append({
			"combatant": c,
			"feet": feet,
			"hp": clampf(float(pool.get_hp()) / float(maxi(1, pool.get_max_hp())), 0.0, 1.0),
			"has_mana": max_mp > 0,
			"mp": clampf(float(pool.get_mp()) / float(max_mp), 0.0, 1.0) if max_mp > 0 else 0.0,
		})
	return out


## The two bar rects (HP, Mana) under feet at `feet` for a body `footprint` tiles wide (world px).
static func bar_rects(feet: Vector2, footprint: int) -> Array[Rect2]:
	var w := UiTokens.FOOT_BAR_WIDTH * maxf(1.0, footprint * 0.8)
	var h := UiTokens.FOOT_BAR_HEIGHT
	var top := feet.y + UiTokens.FOOT_BAR_DROP
	var hp := Rect2(feet.x - w * 0.5, top, w, h)
	var mp := Rect2(hp.position.x, hp.end.y + UiTokens.FOOT_BAR_GAP, w, h)
	return [hp, mp]


func _draw() -> void:
	if _entries.is_empty():
		return
	# One screen pixel in world units at the current zoom.
	var k := get_global_transform_with_canvas().get_scale().x
	var px := 1.0 / k if k > 0.0 else 1.0
	for e: Dictionary in _entries:
		var c: Combatant = e.combatant
		var rects := bar_rects(to_local(e.feet), c.footprint)
		_bar(rects[0], e.hp, UiTokens.FOOT_BAR_HP, px)
		_bar(rects[1], e.mp if e.has_mana else 0.0, UiTokens.FOOT_BAR_MP, px)
		if c.statuses.is_empty():
			continue
		# Status buildup: its own thin strip under the Mana bar (never over the HP fill), icons
		# just right of the bars.
		var entries := c.statuses.entries()
		var strip := Rect2(rects[1].position.x, rects[1].end.y + UiTokens.FOOT_BAR_GAP, rects[1].size.x, UiTokens.FOOT_BAR_STATUS)
		draw_rect(strip.grow(px * 0.5), UiTokens.FOOT_BAR_TRACK)
		UiStatusOverlay.draw_on(self, strip, entries, _t, false)
		var s := UiTokens.FOOT_BAR_ICON
		var x := rects[0].end.x + 1.5
		var cy := (rects[0].position.y + strip.end.y) * 0.5
		for st: Dictionary in entries:
			if st.buildup <= 0:
				continue
			UiStatusOverlay.draw_icon(self, Rect2(x, cy - s * 0.5, s, s), st)
			x += s + 1.0


## One bar: dark track, fill clipped at the value with a faint highlight, a thin warm rim.
func _bar(r: Rect2, fraction: float, color: Color, px: float) -> void:
	draw_rect(r.grow(px * 0.5), UiTokens.FOOT_BAR_TRACK)
	if fraction > 0.0:
		var f := Rect2(r.position, Vector2(r.size.x * fraction, r.size.y))
		draw_rect(f, color)
		draw_rect(Rect2(f.position, Vector2(f.size.x, r.size.y * 0.35)), Color(color.lightened(0.35), 0.6))
	draw_rect(r.grow(px), UiTokens.FOOT_BAR_RIM, false, px)
