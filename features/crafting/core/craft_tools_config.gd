class_name CraftToolsConfig
extends Resource
## Pickaxe stats by grade (BLACKSMITHING_DESIGN.md section 5.4) and the starting tool kit.
## Edit res://data/config/crafting/tools.tres.

@export_group("Boughsteel pickaxe, Quality 1")
## Mining power by grade. Strikes to break a tile = hardness / power, rounded up.
@export var pickaxe_power_c: float = 1.00
@export var pickaxe_power_b: float = 1.35
@export var pickaxe_power_a: float = 1.70
@export var pickaxe_power_s: float = 2.00
## Durability (strikes before repair) by grade.
@export var pickaxe_durability_c: int = 200
@export var pickaxe_durability_b: int = 280
@export var pickaxe_durability_a: int = 340
@export var pickaxe_durability_s: int = 400
## Seconds between swings and reach in tiles, the same at every grade.
@export var pickaxe_swing_interval: float = 0.35
@export var pickaxe_reach_tiles: float = 1.0

@export_group("Starting kit")
## Crafting tools hanging in the workshop at the start (item ids), all at `starting_kit_grade`.
@export var starting_kit: Array[StringName] = [
	&"boughsteel_hammer", &"boughsteel_chisel", &"boughsteel_tongs", &"boughsteel_shovel",
]
## Grade of the starting kit: 1 = C, 2 = B, 3 = A, 4 = S.
@export_range(1, 4) var starting_kit_grade: int = 1


func pickaxe_power(grade: int) -> float:
	match grade:
		CraftGrade.S: return pickaxe_power_s
		CraftGrade.A: return pickaxe_power_a
		CraftGrade.B: return pickaxe_power_b
	return pickaxe_power_c


func pickaxe_durability(grade: int) -> int:
	match grade:
		CraftGrade.S: return pickaxe_durability_s
		CraftGrade.A: return pickaxe_durability_a
		CraftGrade.B: return pickaxe_durability_b
	return pickaxe_durability_c
