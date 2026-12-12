class_name HubMap
## The hand-made test hub (Assignment 001 section 15): one lit room with a station for everything
## a tester needs. Map kind &"hub": no mining, no fog, no cave-ins here.
##
## Letters place stations (see STATIONS); HubFeature draws and runs them. The bed and the surface
## signpost belong to the survival and surface features, which read `home_cell` and
## `surface_trail_cell` from the metadata; the hub only puts a name over them. `V` marks
## `vespera_post_cell`, where the bounty feature puts Dame Vespera's post.

const LEGEND := { ".": &"floor", "#": &"stone" }

## Letter -> station id.
const STATIONS := {
	"C": &"cave", "R": &"restore", "A": &"repair", "T": &"supports", "D": &"debug",
	"O": &"stash", "P": &"practice", "B": &"home", "S": &"surface",
}

const ROWS := [
	"#######################",
	"#.....................#",
	"#.....................#",
	"#..R.....A.....T...D..#",
	"#.....................#",
	"#.....................#",
	"#.S........@........C.#",
	"#.....................#",
	"#.....................#",
	"#..B.....O.....P...V..#",
	"#.....................#",
	"#######################",
]


static func build() -> TerrainMap:
	var rows := PackedStringArray()
	var stations: Array = []
	var meta := {}
	for y in ROWS.size():
		var row: String = ROWS[y]
		var plain := ""
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			plain += "#" if ch == "#" else "."
			if ch == "@":
				meta["spawn_cell"] = cell
			elif ch == "V":
				# Dame Vespera's bounty post (features/bounty), beside the cave entrance.
				meta["vespera_post_cell"] = cell
			elif STATIONS.has(ch):
				var id: StringName = STATIONS[ch]
				stations.append({ "id": id, "cell": cell })
				if id == &"home":
					meta["home_cell"] = cell
				elif id == &"surface":
					meta["surface_trail_cell"] = cell
		rows.append(plain)
	var map := TerrainMap.from_rows(rows, LEGEND)
	for k: String in meta:
		map.metadata[k] = meta[k]
	map.metadata["stations"] = stations
	map.metadata["obstacles"] = [] as Array[Vector2i]
	map.metadata["seed"] = "hub"
	return map
