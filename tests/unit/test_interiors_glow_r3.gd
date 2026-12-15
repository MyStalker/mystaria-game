extends TestCase
## R3 glow (Stalker: "jagged and poorly attached"): the attic's distance maps are the sub-pixel
## rebuilds (tools/art/build_interior_sdf.py, *_sdf_<obj>_subpx.png), their outline is not
## stair-stepped, the shader's softer settings reach the material, and clicks still hit every
## object, right up to its outline.

const ATTIC := preload("res://data/interiors/attic.tres")
const IDS: Array[StringName] = [&"smelting", &"casting", &"forging", &"quenching", &"bed", &"storage", &"exit"]
const INSIDE := {
	&"smelting": Vector2(518, 245), &"casting": Vector2(1245, 450), &"forging": Vector2(1417, 733),
	&"quenching": Vector2(1432, 515), &"bed": Vector2(793, 407), &"storage": Vector2(303, 659),
	&"exit": Vector2(827, 785),
}


func _l8(path: String) -> Image:
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	return img


func _view() -> InteriorView:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	add_child(holder)
	var view := InteriorView.new()
	holder.add_child(view)
	view.size = holder.size
	view.setup(ATTIC, &"day")
	view.reduced_override = 0
	view.set_process(false)
	return view


func test_subpixel_distance_maps_load_next_to_the_art_pack() -> void:
	for h in ATTIC.hotspots:
		for v in [&"day", &"night"]:
			var path: String = h.sdf_path(v)
			check(path.ends_with("_sdf_%s_subpx.png" % h.id), "%s %s uses the sub-pixel map (%s)" % [h.id, v, path])
			check(path.contains("/%s/" % v), "%s %s: the map of its own variant" % [h.id, v])
			var tex := load(path) as Texture2D
			check(tex != null, "%s %s: loads" % [h.id, v])
			if tex != null:
				check_eq(Vector2i(tex.get_size()), ATTIC.source_size, "%s %s: full canvas" % [h.id, v])
			# The art pack's own map is left in place (never overwritten).
			check(ResourceLoader.exists(path.replace("_subpx", "")), "%s %s: original map kept" % [h.id, v])


func test_outline_is_not_stair_stepped() -> void:
	var rng: float = ATTIC.sdf_range_px
	for h in ATTIC.hotspots:
		for v in [&"day", &"night"]:
			var mask := _l8(h.mask_path(v)).get_data()
			var sdf := _l8(h.sdf_path(v)).get_data()
			var w: int = ATTIC.source_size.x
			var hgt: int = ATTIC.source_size.y
			var levels := {}
			var worst_jump := 0.0
			var mid := 0
			var mid_close := 0
			var crossings := 0
			for y in range(0, hgt):
				var row := y * w
				for x in range(0, w - 1):
					var m := mask[row + x]
					var m2 := mask[row + x + 1]
					if m > 0 and m < 255:
						levels[sdf[row + x]] = true
						# Half-covered pixels sit on the outline: well under a pixel from it.
						if m >= 90 and m <= 165:
							mid += 1
							if absf((sdf[row + x] - 128.0) * rng / 127.0) < 0.6:
								mid_close += 1
					if (m >= 128) != (m2 >= 128):
						crossings += 1
						var d1 := (sdf[row + x] - 128.0) * rng / 127.0
						var d2 := (sdf[row + x + 1] - 128.0) * rng / 127.0
						worst_jump = maxf(worst_jump, absf(d2 - d1))
			var tag := "%s %s" % [h.id, v]
			check(crossings > 20, "%s: has an outline (%d crossings)" % [tag, crossings])
			# A map built from a hard mask jumps -1 -> +1 (2 px) between neighbours across the
			# outline and uses only 2-4 levels there; a true distance changes by at most 1 px per
			# pixel (+ half a level of rounding each side).
			check(worst_jump <= 1.55, "%s: distance changes smoothly across the outline (worst %.2f px)" % [tag, worst_jump])
			check(levels.size() >= 6, "%s: edge pixels take intermediate distances (%d levels)" % [tag, levels.size()])
			# Half-covered pixels sit on the outline (a hard-mask map puts every one of them a whole
			# pixel off). A few may be further where the trace's edge is blurry, so 95%.
			check(mid > 0 and mid_close >= mid * 0.95, "%s: half-covered pixels lie on the outline (%d of %d within 0.6 px)" % [tag, mid_close, mid])


func test_sampled_distance_ramps_through_the_outline() -> void:
	# Walk across the chest's and the bed's outlines a tenth of a pixel at a time (bilinear, as
	# the shader samples): the distance passes through every value in between, no plateau.
	var map := InteriorHitMap.load_variant(ATTIC, &"day")
	for id in [&"storage", &"bed"]:
		var b := map.bounds(id)
		var y: float = map.centre(id).y
		var x := b.position.x - 4.0
		while map.coverage(id, Vector2(x, y)) < 0.5 and x < b.end.x:
			x += 1.0
		var values := {}
		var prev := map.signed_distance(id, Vector2(x - 3.0, y))
		var worst := 0.0
		var t := x - 3.0
		while t <= x + 3.0:
			var d := map.signed_distance(id, Vector2(t, y))
			values[snappedf(d, 0.05)] = true
			worst = maxf(worst, absf(d - prev))
			prev = d
			t += 0.1
		check(values.size() > 30, "%s: many distinct distances across 6 px (%d)" % [id, values.size()])
		check(worst < 0.2, "%s: no jump between 0.1 px steps (worst %.2f)" % [id, worst])


func test_clicks_hit_every_object_up_to_its_outline() -> void:
	for v in [&"day", &"night"]:
		var map := InteriorHitMap.load_variant(ATTIC, v)
		for id in IDS:
			check_eq(map.pick(INSIDE[id], 87.0), id, "%s: a click deep in the %s picks it" % [v, id])
			# Every 5th half-covered-or-more outline pixel picks its own object (or, where two
			# traces overlap, the deeper one) and never nothing.
			var mask := _l8(ATTIC.hotspots.filter(func(h): return h.id == id)[0].mask_path(v)).get_data()
			var w: int = ATTIC.source_size.x
			var b := map.bounds(id)
			var tried := 0
			var own := 0
			var none := 0
			for y in range(int(b.position.y), int(b.end.y)):
				for x in range(int(b.position.x), int(b.end.x)):
					var m := mask[y * w + x]
					if m < 128 or m == 255:
						continue
					tried += 1
					if tried % 5 != 0:
						continue
					var got := map.pick(Vector2(x + 0.5, y + 0.5), 87.0)
					if got == id:
						own += 1
					elif got == &"":
						none += 1
			check(tried > 10, "%s %s: edge pixels found (%d)" % [v, id, tried])
			check_eq(none, 0, "%s %s: no outline pixel picks nothing" % [v, id])
			check(own >= (tried / 5) * 0.9, "%s %s: its outline picks it (%d of %d)" % [v, id, own, tried / 5])
			# Just outside the outline the distance map still finds it.
			var c := map.centre(id)
			var p := INSIDE[id] as Vector2
			var dir := (p - c).normalized() if p.distance_to(c) > 1.0 else Vector2.RIGHT
			var q := p
			while map.is_inside(id, q):
				q += dir
			var d := map.signed_distance(id, q + dir * 3.0)
			check(d < 0.0 and d > -6.0, "%s %s: 3 px past the outline is a few px outside (%.2f)" % [v, id, d])


func test_view_clicks_route_to_each_object() -> void:
	for id in IDS:
		var view := _view()
		var fired: Array[StringName] = []
		view.activated.connect(func(a: StringName) -> void: fired.append(a))
		var ev := InputEventMouseMotion.new()
		ev.position = view.to_local_point(INSIDE[id])
		ev.relative = Vector2(3, 0)
		view._gui_input(ev)
		var click := InputEventMouseButton.new()
		click.position = view.to_local_point(INSIDE[id])
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		view._gui_input(click)
		check_eq(view.pending(), id, "a click on the %s starts its activation" % id)
		var t := 0.0
		while t < 1.0:
			view._process(1.0 / 60.0)
			t += 1.0 / 60.0
		check_eq(fired, [id] as Array[StringName], "and opens it once")
		view.get_parent().queue_free()


func test_softer_glow_reaches_the_shader() -> void:
	var cfg := InteriorGlowConfig.new()
	check(cfg.rim_softness_px >= 1.2, "the rim is soft (at least 1.2 px)")
	check(cfg.rim_strength < 1.3 and cfg.glow_strength < 1.0, "rim and halo softer than before (1.3 / 1.0)")
	check(cfg.soft_limit > 1.0, "a soft limit, not a hard clamp")
	var view := _view()
	view._process(0.0)
	var m := view._glow_mat
	check_near(float(m.get_shader_parameter("rim_softness_px")), ATTIC.glow.rim_softness_px, 0.001, "softness set on the material")
	check_near(float(m.get_shader_parameter("soft_limit")), ATTIC.glow.soft_limit, 0.001, "soft limit set on the material")
	check_near(float(m.get_shader_parameter("rim_strength")), ATTIC.glow.rim_strength, 0.001, "rim strength set on the material")
	var code := (load("res://features/interiors/interior_glow.gdshader") as Shader).code
	check(not code.contains("clamp(a + b"), "no hard clamp on the summed light")
	view.get_parent().queue_free()
