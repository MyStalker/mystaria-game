class_name CraftRules
extends RefCounted
## Every crafting tunable in one bundle. CraftRules.load_default() reads the .tres files in
## res://data/config/crafting/; tests build their own or change a loaded copy.

const CONFIG_DIR := "res://data/config/crafting/"

var grades: CraftGradesConfig
var stamina: CraftStaminaConfig
var materials: CraftMaterialsConfig
var stations: CraftStationsConfig
var records_xp: CraftRecordsXpConfig
var transmutation: CraftTransmutationConfig
var tools: CraftToolsConfig
var speed: CraftSpeedConfig


## `copy` = true returns private copies, so a test can change values without touching the
## shared resources.
static func load_default(copy: bool = false) -> CraftRules:
	var r := CraftRules.new()
	r.grades = _load("grades.tres", CraftGradesConfig.new(), copy)
	r.stamina = _load("stamina.tres", CraftStaminaConfig.new(), copy)
	r.materials = _load("materials.tres", CraftMaterialsConfig.new(), copy)
	r.stations = _load("stations.tres", CraftStationsConfig.new(), copy)
	r.records_xp = _load("records_xp.tres", CraftRecordsXpConfig.new(), copy)
	r.transmutation = _load("transmutation.tres", CraftTransmutationConfig.new(), copy)
	r.tools = _load("tools.tres", CraftToolsConfig.new(), copy)
	r.speed = _load("minigame_speed.tres", CraftSpeedConfig.new(), copy)
	return r


## Map kinds where the workshop stands beside Rascal's home (a map can also set metadata
## "workshop_cell"). Kept with the station tiers in stations.tres.
func stations_in_world_kinds() -> Array[StringName]:
	return stations.in_world_kinds


static func _load(file: String, fallback: Resource, copy: bool) -> Resource:
	var path := CONFIG_DIR + file
	if not ResourceLoader.exists(path):
		push_warning("CraftRules: %s is missing, using built-in defaults" % path)
		return fallback
	var res := load(path)
	return res.duplicate(true) if copy else res
