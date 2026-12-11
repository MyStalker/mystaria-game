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

@export var display_name: String = "Mould"
@export var rows: PackedStringArray = PackedStringArray(["333"])


func width() -> int:
	return rows[0].length() if not rows.is_empty() else 0


func height() -> int:
	return rows.size()


## Depth of the cell at (x, y): 0 for no cavity, else 1 to 3.
func depth_at(x: int, y: int) -> int:
	if y < 0 or y >= rows.size() or x < 0 or x >= rows[y].length():
		return 0
	var ch := rows[y][x]
	return int(ch) if ch in ["1", "2", "3"] else 0


static func load_id(id: String) -> CastingMould:
	var path := "res://data/config/crafting/moulds/%s.tres" % id
	if ResourceLoader.exists(path):
		return load(path) as CastingMould
	push_warning("Casting: no mould '%s' at %s; using the billet mould" % [id, path])
	return load("res://data/config/crafting/moulds/billet.tres") as CastingMould
