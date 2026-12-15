class_name CastingMould
extends Resource
## One mould shape for the casting minigame, seen from above. Each recipe's cast step names its
## mould in its params ("mould": "billet"); the file is res://data/config/crafting/moulds/<id>.tres.
##
## The shape is drawn in text, one string per row, one character per cell:
##   1  a thin, shallow cell (an edge or a tip: pour slowly here)
##   2  a medium cell
##   3  a thick, deep cell (the body: it takes a fast pour)
##   .  no cavity (the mould face; metal poured here is wasted)
## Every row must be the same length.
##
## A mould for a forged part sets `forge_shape` instead: its cavity is then the forging
## minigame's target shape of that name (res://data/config/crafting/forging.tres), so the casting
## is exactly the shape the smith goes on to forge. Depths come from the forge drawing: cells
## where the billet sits ("B") are thick, shape cells ("#") next to them medium, the rest thin.

const FORGING_CONFIG := "res://data/config/crafting/forging.tres"

@export var display_name: String = "Mould"
@export var rows: PackedStringArray = PackedStringArray(["333"])
## Name of a forging target shape to take the cavity from; empty = use `rows`.
@export var forge_shape: StringName = &""

var _resolved: bool = false


func width() -> int:
	_resolve()
	return rows[0].length() if not rows.is_empty() else 0


func height() -> int:
	_resolve()
	return rows.size()


## Depth of the cell at (x, y): 0 for no cavity, else 1 to 3.
func depth_at(x: int, y: int) -> int:
	_resolve()
	if y < 0 or y >= rows.size() or x < 0 or x >= rows[y].length():
		return 0
	var ch := rows[y][x]
	return int(ch) if ch in ["1", "2", "3"] else 0


func _resolve() -> void:
	if _resolved:
		return
	_resolved = true
	if forge_shape == &"":
		return
	var forging := load(FORGING_CONFIG) as ForgingConfig
	if forging == null or not forging.shapes.has(forge_shape):
		push_warning("Casting: forging has no shape '%s'; mould '%s' keeps its own rows" % [forge_shape, display_name])
		return
	rows = rows_from_forge_shape(forging.shape_rows(forge_shape))


## Turns a forging drawing ("." empty, "#" shape, "B" shape where the billet sits) into mould
## rows, trimmed to the shape's bounding box.
static func rows_from_forge_shape(drawing: PackedStringArray) -> PackedStringArray:
	var h := drawing.size()
	var w := drawing[0].length() if h > 0 else 0
	var is_shape := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and drawing[y][x] in ["#", "B"]
	var x0 := w
	var x1 := -1
	var y0 := h
	var y1 := -1
	for y in h:
		for x in w:
			if is_shape.call(x, y):
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	var out := PackedStringArray()
	if x1 < 0:
		return out
	for y in range(y0, y1 + 1):
		var line := ""
		for x in range(x0, x1 + 1):
			var ch := drawing[y][x]
			if ch == "B":
				line += "3"
			elif ch == "#":
				var by_billet := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h and drawing[ny][nx] == "B":
						by_billet = true
				line += "2" if by_billet else "1"
			else:
				line += "."
		out.append(line)
	return out


static func load_id(id: String) -> CastingMould:
	var path := "res://data/config/crafting/moulds/%s.tres" % id
	if ResourceLoader.exists(path):
		var m := load(path) as CastingMould
		if m != null:
			m._resolve()
		return m
	push_warning("Casting: no mould '%s' at %s; using the billet mould" % [id, path])
	return load("res://data/config/crafting/moulds/billet.tres") as CastingMould
