class_name OreVeinRule
extends Resource
## How one kind of ore is scattered through a generated cave. One rule per ore type in the
## CaveGenConfig resource; adding an ore is a new rule, no code changes.
##
## "Along the path" means how far a spot is along the main path, from 0 (the entrance) to 1
## (the exit door). Rock off the path counts as the nearest point of the path.

## Terrain placed for each ore-bearing tile (a TerrainDef id, e.g. &"coal_ore_rock").
@export var terrain_id: StringName = &"coal_ore_rock"
## How common: veins per screen of main path. A 5-screen cave with 2.0 gets 10 veins.
@export var veins_per_screen: float = 2.0
## At least this many veins per cave, however short the cave (0 = none guaranteed).
@export var min_veins: int = 0
## Where along the path this ore can appear (0 = entrance, 1 = exit door). Use a late window,
## e.g. 0.75 to 1.0, for ore that should only show up near the end.
@export_range(0.0, 1.0) var appears_from: float = 0.0
@export_range(0.0, 1.0) var appears_until: float = 1.0
## How far from the main path (in tiles) veins may start. 0 = anywhere in the rock.
@export var max_tiles_from_path: float = 0.0
## Vein size in tiles (min, max) for a vein at the entrance and for one at the exit door. Veins
## in between get sizes in between, so veins grow larger the deeper you go.
@export var size_at_entrance := Vector2i(4, 7)
@export var size_at_exit := Vector2i(10, 16)
## Share of this ore's veins that show on a passage or room wall. The rest are buried: no tile
## touches open ground, so they are found by prospecting and digging.
@export_range(0.0, 1.0) var exposed_share: float = 0.25
## How strongly veins stretch along one random axis (0 = round blobs, 2+ = elongated seams).
@export var elongation: float = 1.5


## Vein count for a cave whose main path is `screens` long.
func vein_count(screens: float) -> int:
	return maxi(min_veins, roundi(veins_per_screen * screens))


## (min, max) vein size for a vein `along` the path (0..1).
func size_range(along: float) -> Vector2i:
	var t := clampf(along, 0.0, 1.0)
	var lo := maxi(1, roundi(lerpf(size_at_entrance.x, size_at_exit.x, t)))
	var hi := roundi(lerpf(size_at_entrance.y, size_at_exit.y, t))
	return Vector2i(lo, maxi(lo, hi))


func allows(along: float, tiles_from_path: float = 0.0) -> bool:
	if max_tiles_from_path > 0.0 and tiles_from_path > max_tiles_from_path:
		return false
	return along >= appears_from - 0.0001 and along <= appears_until + 0.0001
