extends TestCase
## The D-scale demo (features/cave_art/d_scale_demo.gd, Morrie's D-scale art test): off unless a
## flag is on; the D art keeps the base names and world sizes but draws at its own density; the
## spacing switch only zooms the camera by 4/3 and draws characters at 3/4, so they keep their
## size on screen while the map, collision and reach stay in 32 px cells.


func _reset() -> void:
	DScaleDemo.art_override = -1
	DScaleDemo.spacing_override = -1
	CharacterSprites.use_detail = false
	CharacterSprites.actor_scale = 1.0


func test_off_by_default() -> void:
	check(not DScaleDemo.art_on(), "D art is off without a flag")
	check(not DScaleDemo.spacing_on(), "D spacing is off without a flag")
	check(CaveArtLibrary.shared() == CaveArtLibrary.base(), "the game uses the base cave art")
	check_eq(Grid.TILE_SIZE, 32, "cells stay 32 px")
	_reset()


func test_d_art_keeps_world_size_but_draws_denser() -> void:
	var base := CaveArtLibrary.base()
	var d := CaveArtLibrary.d_detail()
	for sprite: StringName in [&"bucket", &"bedroll"]:
		var bs: Vector2 = base.world_size(sprite)
		var ds: Vector2 = d.world_size(sprite)
		check_near(ds.x, bs.x, 0.5, "%s keeps its world width in D" % sprite)
		check(d.ppu_of(sprite) > base.ppu_of(sprite) * 1.5, "%s D art is denser (%.2f vs %.2f)" % [sprite, d.ppu_of(sprite), base.ppu_of(sprite)])
	DScaleDemo.art_override = 1
	check(CaveArtLibrary.shared() == d, "the D flag switches the cave art to the D set")
	_reset()


func test_spacing_zooms_camera_and_shrinks_actors_to_match() -> void:
	var cam := FollowCamera.new()
	add_child(cam)
	var before := cam.current_zoom_level()
	cam.zoom_factor = DScaleDemo.SPACING
	check_near(cam.current_zoom_level() / before, 4.0 / 3.0, 0.001, "D spacing zooms the camera by 4/3")
	var plain := CharacterSprites.sprite_frame(&"rascal", FacingDir.DOWN)
	CharacterSprites.actor_scale = 1.0 / DScaleDemo.SPACING
	var small := CharacterSprites.sprite_frame(&"rascal", FacingDir.DOWN)
	check(not plain.is_empty() and not small.is_empty(), "rascal has a sprite")
	check_near(small.size.x * cam.current_zoom_level(), plain.size.x * before, 0.01, "rascal keeps the same size on screen")
	cam.queue_free()
	_reset()


func test_detail_characters_use_the_d_facings() -> void:
	CharacterSprites.use_detail = true
	for who: StringName in [&"rascal", &"kobold_runt"]:
		var f := CharacterSprites.sprite_frame(who, FacingDir.DOWN)
		check(not f.is_empty(), "%s has a D facing" % who)
		check(String(f.texture.resource_path).contains("characters_d"), "%s draws the D art" % who)
		check(f.size.x > 20.0 and f.size.x < 50.0, "%s D sprite is about a cell wide (%.1f)" % [who, f.size.x])
	_reset()
