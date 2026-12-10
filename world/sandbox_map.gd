class_name SandboxMap
## Hand-authored movement test room (milestone 1). Exercises open floor, one-tile corridors,
## diagonal gaps, pillars, obstacles and every terrain type. Procedural caves replace this for
## expeditions; keep it as a quick regression room.

const LEGEND := {
	".": &"floor", "S": &"floor", "o": &"floor",
	",": &"soft_earth", "#": &"stone", "H": &"hard_rock", "$": &"copper_ore_rock",
	"r": &"rubble", "B": &"bedrock",
}

const ROWS := [
	"########################################",
	"#,,,,,,,#.......#HHHHHHHH#.............#",
	"#,,....,#.......#HH....HH#.....##......#",
	"#,..S...........#H......H#.....##......#",
	"#,......#.......#H..$$..H#.............#",
	"#,,,,,,,#...o...#H..$$..H#.............#",
	"####.####.......#HHH..HHH#######.#######",
	"#.......#.......#.........#............#",
	"#.......###.#####.........#..........###",
	"#...o...#.................#......#.....#",
	"#.......#.........o.......#.....#......#",
	"#.......#.....#.....#..........#.......#",
	"#.......#..........................rrr.#",
	"#.###.###.....#.....#.........$$$..rrr.#",
	"#.#.....#....................$$$$$.....#",
	"#.#.###.#.....................$$$......#",
	"#.#.#B#.#.....,,,,,,,..................#",
	"#...#.#.......,,,,,,,......o.....o.....#",
	"#####.###.....,,,,,,,..................#",
	"#..........#...........HHHHHHHHHH......#",
	"#.#.#.#.#.#.#..........................#",
	"#..........#......#.#.#................#",
	"########################################",
]


static func build() -> TerrainMap:
	var rows := PackedStringArray(ROWS)
	var map := TerrainMap.from_rows(rows, LEGEND)
	var obstacles: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			match rows[y][x]:
				"S":
					map.metadata["spawn_cell"] = Vector2i(x, y)
				"o":
					obstacles.append(Vector2i(x, y))
	map.metadata["obstacles"] = obstacles
	map.metadata["seed"] = "authored"
	return map
