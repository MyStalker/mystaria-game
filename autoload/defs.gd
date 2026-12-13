extends Node
## Registry of data definitions (autoload "Defs"). Loads every resource in res://data/terrain/
## and res://data/items/ at startup. Add content by adding .tres files; no code changes needed.

const TERRAIN_DIR := "res://data/terrain/"
const ITEM_DIR := "res://data/items/"
## Retired ids that still resolve, so older data (saved hotbars, configs, tests) keeps working.
## Adamantite is no longer mined: the raw resource is tungsten ore, and Adamantite is the alloy
## made from it (SMITHING_EXPANSION.md). Retired terrain ids map the same way.
const LEGACY_ITEM_IDS := {&"adamantite_ore": &"tungsten_ore"}
const LEGACY_TERRAIN_IDS := {&"adamantite_ore_rock": &"tungsten_ore_rock", &"adamantite_node": &"tungsten_node"}

var _terrain_list: Array[TerrainDef] = []
var _terrain_index: Dictionary = {}  # StringName -> int
var _items: Dictionary = {}  # StringName -> ItemDef


func _init() -> void:
	# Loaded in _init (not _ready) so other autoloads and scripts can use Defs immediately.
	var terrains: Array[TerrainDef] = []
	for res in _load_dir(TERRAIN_DIR):
		if res is TerrainDef:
			terrains.append(res)
	# Sorted for stable indices across runs and platforms.
	terrains.sort_custom(func(a: TerrainDef, b: TerrainDef) -> bool: return String(a.id) < String(b.id))
	for t in terrains:
		_terrain_index[t.id] = _terrain_list.size()
		_terrain_list.append(t)
	for res in _load_dir(ITEM_DIR):
		if res is ItemDef:
			_items[res.id] = res


func terrain(id: StringName) -> TerrainDef:
	return _terrain_list[terrain_index(id)]


func terrain_index(id: StringName) -> int:
	id = LEGACY_TERRAIN_IDS.get(id, id)
	assert(_terrain_index.has(id), "Unknown terrain id '%s'" % id)
	return _terrain_index.get(id, 0)


func terrain_by_index(index: int) -> TerrainDef:
	return _terrain_list[index]


func terrain_count() -> int:
	return _terrain_list.size()


func all_terrain() -> Array[TerrainDef]:
	return _terrain_list


func item(id: StringName) -> ItemDef:
	id = LEGACY_ITEM_IDS.get(id, id)
	assert(_items.has(id), "Unknown item id '%s'" % id)
	return _items.get(id)


func has_item(id: StringName) -> bool:
	return _items.has(LEGACY_ITEM_IDS.get(id, id))


func all_items() -> Array:
	return _items.values()


static func _load_dir(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	# list_directory resolves exported/remapped resources too, unlike DirAccess.
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			continue
		var res := load(dir + file)
		if res != null:
			out.append(res)
	return out
