class_name SandboxMap
## Hand-authored movement test room (milestone 1). Exercises open floor, one-tile corridors,
## diagonal gaps, pillars, obstacles and every terrain type. Procedural caves replace this for
## expeditions; it stays as the hub's "practice room" and a quick regression room. `hub_door_cell`
## is where the door back to the hub stands.

const LEGEND := {
	".": &"floor", "S": &"floor", "o": &"floor",
	",": &"soft_earth", "#": &"stone", "H": &"hard_rock", "$": &"copper_ore_rock",
	"r": &"rubble", "B": &"bedrock",
}

## Door back to the hub: in the doorway east of the start room.
const HUB_DOOR_CELL := Vector2i(10, 3)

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
	map.metadata["hub_door_cell"] = HUB_DOOR_CELL
	map.metadata["seed"] = "authored"
	return map
