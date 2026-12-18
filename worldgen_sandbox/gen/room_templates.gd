extends RefCounted
## Hand-authored rooms. Edit the drawings to change them.
##
## floor:  #  rock, full height         0-4  floor, that many levels above the room's base
##         O  ore-bearing rock          B    brick, full height
##         > < ^ v  stair climbing east / west / north / south (its level comes from its low side)
## deck:   =  planks whose walking surface is `deck_level`; whatever is in `floor` continues below
## ports:  where a corridor may join each side, as the first of two tiles (the second is one
##         further along the wall), so both tiles must be at the same level
## anchor: a tile the validator must be able to reach
## flood:  water units in every open block at base level

const ROOMS := {
	&"entrance": {
		"label": "Entrance", "role": &"entrance", "anchor": Vector2i(4, 2),
		"floor": [
			"####00###",
			"#0000000#",
			"#0000000#",
			"000000000",
			"000000000",
			"#0000000#",
			"####00###"],
		"ports": {"N": 4, "S": 4, "W": 3, "E": 3},
	},
	&"exit": {
		"label": "Exit", "role": &"exit", "anchor": Vector2i(4, 2),
		"floor": [
			"####00###",
			"#0#000#0#",
			"#0000000#",
			"000000000",
			"000000000",
			"#0#000#0#",
			"####00###"],
		"ports": {"N": 4, "S": 4, "W": 3, "E": 3},
	},
	# The dry way between the two banks is the bridge. The wet way is down and under it.
	&"flooded_basin": {
		"label": "Flooded basin", "role": &"signature", "anchor": Vector2i(5, 4),
		"floor": [
			"####22#####",
			"#22222#222#",
			"22000000022",
			"22000000022",
			"22000000022",
			"22<<000>>22",
			"22000000022",
			"#222#22222#",
			"#####22####"],
		"deck": [
			"           ",
			"           ",
			"           ",
			"           ",
			"  =======  ",
			"           ",
			"           ",
			"           ",
			"           "],
		"deck_level": 2, "flood": 3,
		"ports": {"N": 4, "S": 5, "W": 4, "E": 4},
	},
	# The floor has dropped out along a seam: hop it, or go through the trench.
	&"broken_gallery": {
		"label": "Broken mine gallery", "role": &"signature", "anchor": Vector2i(7, 4),
		"floor": [
			"###22######",
			"#2222122OO#",
			"#222212222#",
			"#222<12222#",
			"22222122222",
			"22222122222",
			"#22221>222#",
			"#OO2212222#",
			"######22###"],
		"supports": [Vector2i(2, 3), Vector2i(8, 3), Vector2i(2, 6), Vector2i(8, 6)],
		"ports": {"N": 3, "S": 6, "W": 4, "E": 4},
	},
	# A high ledge with a lookout platform. You can walk underneath the platform.
	&"overlook": {
		"label": "Overlook", "role": &"signature", "anchor": Vector2i(6, 5), "anchor_level": 2,
		"floor": [
			"####22#####",
			"#222222222#",
			"#222222222#",
			"#222222222#",
			"22220000000",
			"2222<<00000",
			"#222000000#",
			"#000000000#",
			"#####00####"],
		"deck": [
			"           ",
			"           ",
			"           ",
			"           ",
			"      ==   ",
			"      ==   ",
			"           ",
			"           ",
			"           "],
		"deck_level": 2,
		"ports": {"N": 4, "S": 5, "W": 4, "E": 4},
	},
	&"under_bridge": {
		"label": "Bridge crossing", "role": &"plain", "anchor": Vector2i(5, 2),
		"floor": [
			"####00#####",
			"#222000222#",
			"#222000222#",
			"#222000222#",
			"22220002222",
			"22220002222",
			"#222000222#",
			"#2<<000>>2#",
			"#####00####"],
		"deck": [
			"           ",
			"           ",
			"           ",
			"           ",
			"    ===    ",
			"    ===    ",
			"           ",
			"           ",
			"           "],
		"deck_level": 2,
		"ports": {"N": 4, "S": 5, "W": 4, "E": 4},
	},
	&"pillar_hall": {
		"label": "Pillar hall", "role": &"plain", "anchor": Vector2i(1, 1),
		"floor": [
			"####00###",
			"#0000000#",
			"#00##000#",
			"000##0000",
			"000000000",
			"#0000000#",
			"####00###"],
		"ports": {"N": 4, "S": 4, "W": 3, "E": 3},
	},
	&"camp": {
		"label": "Old camp", "role": &"plain", "anchor": Vector2i(1, 1),
		"floor": [
			"####00###",
			"#11<0000#",
			"#1100000#",
			"000000000",
			"000000000",
			"#0000000#",
			"####00###"],
		"ports": {"N": 4, "S": 4, "W": 3, "E": 3},
	},
	&"ore_pocket": {
		"label": "Ore pocket", "role": &"reward", "anchor": Vector2i(4, 3),
		"floor": [
			"####00###",
			"#OO0000O#",
			"#O00000O#",
			"000000000",
			"000000000",
			"#O0000OO#",
			"####00###"],
		"ports": {"N": 4, "S": 4, "W": 3, "E": 3},
	},
}


static func ids(role: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ROOMS:
		if ROOMS[id].role == role:
			out.append(id)
	return out


## The template, optionally mirrored left to right. Stairs and ports swap with it.
static func get_room(id: StringName, mirrored: bool) -> Dictionary:
	var t: Dictionary = ROOMS[id].duplicate(true)
	if not mirrored:
		return t
	var w: int = t.floor[0].length()
	for key in ["floor", "deck"]:
		if t.has(key):
			for y in t[key].size():
				var row := (t[key][y] as String).reverse()
				t[key][y] = row.replace("<", "!").replace(">", "<").replace("!", ">")
	t.anchor = Vector2i(w - 1 - t.anchor.x, t.anchor.y)
	for i in t.get("supports", []).size():
		t.supports[i] = Vector2i(w - 1 - t.supports[i].x, t.supports[i].y)
	t.ports = {"N": w - 2 - t.ports.N, "S": w - 2 - t.ports.S, "W": t.ports.E, "E": t.ports.W}
	return t
