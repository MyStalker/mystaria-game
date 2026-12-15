extends TestCase
## R4 toasts (Stalker, Dec 15): HUD notifications never cover an open panel. HudPlacement keeps the
## panels that take screen space; the XP feed, the top-centre alerts and the messages above the
## dock take the first free place from their usual spot, and go back when the panel closes, at
## 1080p, 720p and 150 % UI scale.

const WORLD := preload("res://world/world.tscn")

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	HeroSheet.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	return world


func _cleanup() -> void:
	AccessibilitySettings.reset()
	if is_instance_valid(world):
		world.queue_free()
	world = null
	await get_tree().process_frame


func _frames(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame


## Shows a quest in the tracker. The bounty feature refills the tracker every frame, so it is
## paused for these tests.
func _show_quest() -> void:
	var bounty := world.features.get_node_or_null(^"Bounty")
	if bounty != null:
		bounty.process_mode = Node.PROCESS_MODE_DISABLED
	world.hud.quest_tracker.set_quest("Capture three escaped runts",
			PackedStringArray(["0/3 delivered to Dame Vespera"]), "Ropes 1 · Captives 0 · Silver 0")


## A mining gain and the frames for the feed to show it and settle.
func _mining_gain(xp: int = 6) -> void:
	MiningFeature.persistent_xp += xp
	await get_tree().create_timer(HudXpFeed.POLL_SECONDS + 0.1).timeout
	await _frames(4)


func _rect(c: Control) -> Rect2:
	return world.hud.placement.rect_of(c)


## A stand-in panel in the HUD root at `r` (root space) that the placement counts.
func _panel_at(r: Rect2) -> Control:
	var p := Control.new()
	p.name = "TestPanel"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = r.position
	p.size = r.size
	p.add_to_group(HudPlacement.GROUP)
	world.hud.native_root.add_child(p)
	return p


# --- The placement itself -------------------------------------------------------------------

func test_find_spot_slides_past_open_panels_and_aside_when_there_is_no_room() -> void:
	var root := Control.new()
	root.size = Vector2(1000, 600)
	add_child(root)
	var place := HudPlacement.new(root, 10.0)
	var top := Control.new()
	top.position = Vector2(700, 10)
	top.size = Vector2(290, 200)
	root.add_child(top)
	place.occupy(&"top", top)
	var want := Rect2(Vector2(690, 10), Vector2(300, 50))
	var gap := HudPlacement.GAP
	check_eq(place.find_spot(want, HudPlacement.DOWN), Vector2(690, 210 + gap), "slides down just past the panel in the way")
	check_eq(place.covered_by(Rect2(place.find_spot(want, HudPlacement.DOWN), want.size)), [] as Array[StringName], "covers nothing there")
	top.visible = false
	check_eq(place.find_spot(want, HudPlacement.DOWN), want.position, "back to its own place when the panel closes")
	top.visible = true
	# A second panel fills the rest of the column: no room down, so it goes left of the first.
	var below := Control.new()
	below.position = Vector2(650, 220)
	below.size = Vector2(340, 370)
	root.add_child(below)
	place.occupy(&"below", below)
	var spot := place.find_spot(want, HudPlacement.DOWN, HudPlacement.LEFT)
	check_eq(spot, Vector2(700 - gap - 300, 10), "no room down the edge: the lane left of the panel")
	# A Callable occupant counts too, and an excluded one doesn't.
	place.occupy(&"strip", func() -> Rect2: return Rect2(0, 0, 1000, 120))
	check(place.covered_by(Rect2(spot, want.size)).has(&"strip"), "Callable occupants count")
	check(not place.covered_by(Rect2(spot, want.size), [&"strip"]).has(&"strip"), "excluded ids don't")
	# Nowhere free at all: the least-covering place it tried, never off the screen.
	place.occupy(&"all", func() -> Rect2: return Rect2(0, 0, 1000, 600))
	var last := place.find_spot(want, HudPlacement.DOWN, HudPlacement.LEFT)
	check(Rect2(last, want.size).end.y <= 600.0 and last.x >= 0.0, "stays on screen with nowhere free (%s)" % last)
	root.queue_free()
	await get_tree().process_frame


## Keeps the bar up for a moment more (it fades after a few seconds).
func _mining_gain_keepalive() -> void:
	MiningFeature.persistent_xp += 1


# --- XP feed ----------------------------------------------------------------------------------

func test_mining_xp_toast_is_clear_of_the_quest_tracker() -> void:
	_make_world()
	await _frames(6)
	_show_quest()
	await _frames(4)
	var tracker := _rect(world.hud.quest_tracker)
	check(tracker.has_area(), "the quest tracker shows under the minimap")
	await _mining_gain()
	var feed := world.hud.xp_feed
	check(feed.visible_tracks().has(&"mining"), "the mining bar shows")
	var bar := feed.shown_rect()
	check(bar.has_area(), "the XP feed has a rect")
	check(not bar.intersects(tracker), "the XP bar is clear of the quest tracker (%s vs %s)" % [bar, tracker])
	check(bar.position.y >= tracker.end.y, "it sits lower, under the quest tracker")
	var minimap := world.hud.find_child("Minimap", true, false) as Control
	if minimap != null:
		check(not bar.intersects(_rect(minimap)), "and clear of the minimap")
	check(absf(bar.end.x - (world.hud.native_root.size.x - HudXpFeed.RIGHT_MARGIN)) < 1.0, "still at the right edge")
	# The quest tracker closes: the bar moves back up under the minimap.
	world.hud.quest_tracker.set_quest("")
	_mining_gain_keepalive()
	await _frames(4)
	var up := feed.shown_rect()
	check(up.position.y < bar.position.y, "back up when the quest tracker closes (%s -> %s)" % [bar.position.y, up.position.y])
	await _cleanup()


func test_xp_toast_moves_when_a_panel_opens_and_back_when_it_closes() -> void:
	_make_world()
	await _frames(6)
	await _mining_gain()
	var feed := world.hud.xp_feed
	var home := feed.shown_rect()
	check(home.has_area(), "the bar shows")
	# A panel opens right where the bar is.
	var panel := _panel_at(Rect2(home.position - Vector2(10, 10), home.size + Vector2(20, 20)))
	await _frames(3)
	var moved := feed.shown_rect()
	check(not moved.intersects(_rect(panel)), "the bar moved off the open panel (%s)" % moved)
	check(moved.position.y > home.position.y, "lower down")
	# The panel resizes (a collapse): the bar follows.
	panel.size.y = 8
	await _frames(3)
	var follow := feed.shown_rect()
	check(not follow.intersects(_rect(panel)) and follow.position.y < moved.position.y, "follows the panel as it shrinks")
	# It closes: back home.
	panel.visible = false
	await _frames(3)
	check(feed.shown_rect().position.is_equal_approx(home.position), "back in its own place when the panel closes")
	panel.queue_free()
	# The top-centre alerts give way the same way: a panel at the top centre pushes them down.
	world.hud.level_up_notice.show_for(HeroSheet.get_persistent())
	await _frames(3)
	var notice := _rect(world.hud.level_up_notice)
	check(notice.has_area() and absf(world.hud.alerts_top() - Hud.NATIVE_MARGIN) < 1.0, "the level-up notice at the top")
	var blocker := _panel_at(Rect2(Vector2(notice.position.x, 0), Vector2(notice.size.x, notice.end.y + 20)))
	await _frames(3)
	var pushed := _rect(world.hud.level_up_notice)
	check(not pushed.intersects(_rect(blocker)) and pushed.position.y > notice.position.y, "slides below a panel at the top centre")
	blocker.queue_free()
	await _frames(3)
	check(absf(world.hud.alerts_top() - Hud.NATIVE_MARGIN) < 1.0, "back to the top when it goes")
	world.hud.level_up_notice.hide()
	# The hints above the dock rise above a panel opened over them.
	world.hud.show_hint("Inventory full", 30.0)
	await _frames(4)
	var hint := _rect(world.hud.find_child("HintPill", true, false) as Control)
	check(hint.has_area(), "the hint shows")
	var over := _panel_at(Rect2(hint.position - Vector2(40, 4), hint.size + Vector2(80, 8)))
	await _frames(4)
	var lifted := _rect(world.hud.find_child("HintPill", true, false) as Control)
	check(world.hud.message_lift() > 0.0 and not lifted.intersects(_rect(over)), "the hint rises above the panel")
	over.queue_free()
	await _frames(4)
	check_eq(world.hud.message_lift(), 0.0, "and settles back")
	await _cleanup()


func test_xp_toast_with_the_pack_window_open() -> void:
	_make_world()
	await _frames(6)
	_show_quest()
	world.hud.inventory_window.visible = true
	await _frames(4)
	await _mining_gain()
	var bar := world.hud.xp_feed.shown_rect()
	var pack := _rect(world.hud.inventory_window)
	check(pack.has_area(), "the pack window is open")
	check(not bar.intersects(pack), "the XP bar is clear of the pack window (%s vs %s)" % [bar, pack])
	check(not bar.intersects(_rect(world.hud.quest_tracker)), "and of the quest tracker")
	await _cleanup()


## The project stretches the 1920x1080 canvas to the window (canvas_items, expand), so a 1280x720
## window lays the HUD out exactly as 1080p does; what changes the room the HUD has is the UI
## scale (150 % leaves a 1280x720 root, the same as a 720p screen would at 1:1). The window itself
## isn't resized here, and the HUD root takes the scale as its fixed_scale rather than through the
## global setting: either would leak into later tests (the pause menu's settings window keeps a
## layout made at another scale).
func test_toasts_clear_at_720p_and_150_percent_ui_scale() -> void:
	for ui: float in [1.0, 1.25, 1.5]:
		_make_world()
		(world.hud.native_root as UiScaleRoot).fixed_scale = ui
		await _frames(6)
		_show_quest()
		world.hud.level_up_notice.show_for(HeroSheet.get_persistent())
		world.hud.show_tutorial("Prospecting", "Hold the prospector and [b]left click[/b] to listen for ore.")
		await _frames(4)
		await _mining_gain()
		await _frames(4)
		var label := "UI %d %%" % roundi(ui * 100.0)
		var root := world.hud.native_root
		check_near(root.scale.x, ui, 0.001, label + ": HUD at the UI scale")
		var area := root.get_viewport().get_visible_rect().size
		check(root.size.distance_to(area / ui) < 1.0, label + ": the HUD root is the screen at that scale (%s)" % root.size)
		var bar := world.hud.xp_feed.shown_rect()
		check(bar.has_area(), label + ": the bar shows")
		var covered := world.hud.placement.covered_by(bar)
		check(covered.is_empty(), label + ": the XP bar covers no open panel (%s at %s)" % [covered, bar])
		check(Rect2(Vector2.ZERO, root.size).encloses(bar), label + ": on screen (%s in %s)" % [bar, root.size])
		check(not bar.intersects(_rect(world.hud.quest_tracker)), label + ": clear of the quest tracker")
		check(not bar.intersects(_rect(world.hud.level_up_notice)), label + ": clear of the level-up notice")
		check(not bar.intersects(_rect(world.hud.tutorial_window)), label + ": clear of the tutorial window")
		await _cleanup()
