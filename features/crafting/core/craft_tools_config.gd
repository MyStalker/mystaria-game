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
## Every crafting tool works at this one quality, whatever grade the item carries (Stalker,
## Dec 17: "We're going to remove tools of different quality for now"). 1 = C, the quality of the
## kit that was playtested. Stations and forge tiers keep their tiers.
@export_range(1, 4) var standard_tool_grade: int = 1
## Copies of a kit tool hanging in the workshop at the start (item id -> copies). Tools not
## listed get one. The four carving tools of each kind are a demo allowance so a broken tool
## can be swapped for a spare; they are not a rule that replacements are free.
@export var starting_kit_copies: Dictionary[StringName, int] = {}

@export_group("Crafting tool durability")
## Durability of a fresh crafting tool by design, in wear units, before the tool material's
## durability_multiplier (materials.tres). A minigame charges wear through
## CraftMinigameContext.wear(): one unit per ordinary action (a forging blow), or one unit per
## unit of material removed for carving (see carving.tres). Designs not listed never wear out.
@export var crafting_tool_durability: Dictionary[StringName, float] = {}
## Wear per ordinary action by design for the existing minigames (hammer blow, chisel cut,
## shovel scoop, tongs grip). 0 turns wear off for that design.
@export var wear_per_action: Dictionary[StringName, float] = {}


## Fresh durability of a tool of `design` made of `material` (0 = never wears out).
func max_durability(design: StringName, material: CraftMaterialDef) -> float:
	var base: float = crafting_tool_durability.get(design, 0.0)
	return base * (material.durability_multiplier if material != null else 1.0)


func kit_copies(item_id: StringName) -> int:
	return maxi(1, starting_kit_copies.get(item_id, 1))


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
