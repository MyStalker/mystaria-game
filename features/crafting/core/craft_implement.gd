class_name CraftImplement
extends RefCounted
## One implement a minigame acts with: a hand tool (hammer, shovel), a station (furnace, forge)
## or a station part (bellows, anvil). Its grade changes how hard the minigame is to play
## cleanly. It must NEVER change the best possible score (BLACKSMITHING_DESIGN.md section 4.3).
##
## Minigames read:
##   power      work one action achieves (1.00 at grade S / High, 0.70 at grade C / Low)
##   precision  how forgiving the action is (same scale)
##   sway       0 (none) to 1 (strong): how much visible sway to add for the player to counter
##   by_power(best, worst) / by_precision(best, worst)  a setting scaled between its value with
##              the best implement and its value with the worst one
##   value(name)  tier values of a station (furnace_max_temperature...)
##   material   CraftMaterialDef of a tool (force, area, fine control, stamina, heat safety)

enum Kind { TOOL, STATION, PART }

## The name the minigame asked for: a tool design (&"hammer"), a station kind (&"furnace") or a
## part slot (&"bellows").
var role: StringName
var kind: Kind = Kind.TOOL
var display_name: String = ""
## Item id of a tool or installed part; empty for stations and built-in parts.
var item_id: StringName = &""
## Which copy of a stacked tool this is (CraftToolWear keeps durability per copy).
var copy_index: int = 0
## 1 = C ... 4 = S. Stations and built-in parts report the grade their tier is like.
var grade: int = CraftGrade.C
## Label shown in reviews: the grade letter for tools, the tier name for stations.
var grade_label: String = "C"
var power: float = 1.0
var precision: float = 1.0
var sway: float = 0.0
## Stations and built-in parts: the forge tier's room for error (1.0 = the A forge). Tools 1.0.
var tolerance: float = 1.0
var material: CraftMaterialDef
## Station tier values (empty for tools).
var values: Dictionary = {}
## True when the step asked for this implement and Rascal has none (the minigame then gets a
## neutral stand-in so it can still run in tests; a real run is refused before it starts).
var missing: bool = false

var _worst_power: float = 0.7
var _best_power: float = 1.0
var _worst_precision: float = 0.7
var _best_precision: float = 1.0


func set_scale(grades: CraftGradesConfig) -> void:
	_worst_power = grades.power_c
	_best_power = grades.power_s
	_worst_precision = grades.precision_c
	_best_precision = grades.precision_s
	sway = grades.sway_for_precision(precision)


## A setting that is `at_best` with the best implement and `at_worst` with the worst, scaled by
## this implement's precision. Example: timing window 0.20 s down to 0.14 s.
func by_precision(at_best: float, at_worst: float) -> float:
	if is_equal_approx(_best_precision, _worst_precision):
		return at_best
	return lerpf(at_best, at_worst, clampf((_best_precision - precision) / (_best_precision - _worst_precision), 0.0, 1.0))


## Same as by_precision, scaled by power.
func by_power(at_best: float, at_worst: float) -> float:
	if is_equal_approx(_best_power, _worst_power):
		return at_best
	return lerpf(at_best, at_worst, clampf((_best_power - power) / (_best_power - _worst_power), 0.0, 1.0))


func value(key: StringName, default: float = 0.0) -> float:
	return values.get(key, default)


## "Boughsteel hammer (C)" or "Furnace (Low)".
func describe() -> String:
	return display_name if grade_label == "" else "%s (%s)" % [display_name, grade_label]
