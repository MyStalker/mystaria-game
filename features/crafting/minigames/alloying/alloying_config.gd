class_name AlloyingConfig
extends Resource
## Every number the alloying minigame plays by (SMITHING_EXPANSION.md, section 6 of the spec:
## a short stage, load the ingredients, mix them, the proportions and the evenness both count).
## Values live in res://data/config/crafting/alloying.tres; TUNING.md in this folder explains
## them in plain words.
##
## Not here, because they belong to someone else:
##   - what the step consumes (6 iron ore + 2 coal, 2 sintered tungsten + 1 iron ore): the recipe
##     step's inputs (data/recipes/*.tres)
##   - par time: the recipe step (15 s)
##   - stamina per load and per stir: stamina.tres (alloy_load, alloy_stir)
##   - how heavy the charge handles: the material (materials.tres, manipulation_speed and
##     mass_multiplier; Adamantite 0.5 and 2.0)
##
## How grade enters (never as a cap on the score, only as harder play):
##   furnace precision   the room for error on the proportions, and how even the mix has to be
##                       to count as fully mixed

@export_group("Alloys")
## The alloys this minigame knows, with their ingredients and target proportions.
@export var mixes: Array[AlloyingMixDef] = []

@export_group("Crucible")
## Columns of the mixing crucible (its width in powder cells).
@export var bed_columns: int = 48
## Rows of the crucible (its depth in powder cells).
@export var bed_rows: int = 22
## Rows a level, full charge comes up to: the fill line. The charge is bed_columns x fill_rows
## cells.
@export var fill_rows: int = 15
## Least share of the fill line that must be loaded before the charge can be tipped out.
@export var min_fill_share: float = 0.9
## Most the crucible takes, as a share of the fill line. Pouring stops there.
@export var capacity_share: float = 1.25
## Steepest a heap may stand, in cells of height difference between neighbouring columns; a
## higher heap slides its top cell sideways (the powder's angle of repose).
@export var repose_step: int = 1

@export_group("Measuring cups")
## Measuring cups on the bench (Stalker, Dec 15: two cups that are weighed, then the mixing bin).
@export var cup_count: int = 2
## Most a cup holds, as a share of the fill line (the largest share any alloy asks for must fit).
@export var cup_capacity_share: float = 0.85
## Weight of one cell of powder, in grams, for the scales under the cups and the bin. One weight
## for every ingredient, so the share by weight is the share the proportions are scored on.
@export var grams_per_cell: float = 5.0
## Cells a right click scoops out of a cup, back to its supply.
@export var scoop_cells: int = 6
## Cells per second a cup empties into the mixing bin while it is tipped. Not slowed by a heavy
## material: a tipped cup empties by gravity (scooping and stirring are what drag). Quicker than
## scooping from a supply, so measuring in cups adds little time to the step.
@export var tip_cells_per_second: float = 900.0

@export_group("Recipe book")
## Quality tiers the recipe book lists for every alloy (Quality I to this).
@export var book_quality_tiers: int = 5

@export_group("Loading")
## Cells of powder a supply pours into a cup per second while it is held.
## Multiplied by the material's manipulation_speed (Adamantite 0.5): a heavy charge pours slower.
@export var pour_cells_per_second: float = 240.0
## Seconds a poured grain takes to fall from the spout into the crucible. Grains in the air are
## drawn but not yet counted on the gauge, so a player who lets go on the line overshoots by
## what is still falling.
@export var fall_seconds: float = 0.3
## Columns either side of the spout the stream lands across.
@export var stream_spread_columns: float = 3.0
## Where the outermost spouts stand, as a share of the crucible width in from each wall.
@export var spout_margin_share: float = 0.2
## Cells poured per alloy_load stamina charge.
@export var stamina_load_cells: float = 40.0

@export_group("Proportions")
## Share either side of each target proportion that still counts as exact, with the best
## furnace (precision 1.00).
@export var ratio_tolerance_best: float = 0.04
## The same with the worst furnace (precision 0.70).
@export var ratio_tolerance_worst: float = 0.005
## Error in the worst-off ingredient's share at which the proportions part of precision reaches 0.
@export var ratio_zero_error: float = 0.06
## Error in any ingredient's share that ruins the charge outright (an F): it will not take.
@export var fail_ratio_error: float = 0.25

@export_group("Stirring")
## Radius of the stirring paddle, in cells.
@export var paddle_radius: float = 4.5
## Fastest the paddle moves through Boughsteel's charge, in cells per second. Multiplied by the
## material's manipulation_speed (Adamantite 0.5).
@export var paddle_max_speed: float = 110.0
## How quickly the paddle gets going, in cells per second per second. Divided by the material's
## mass (Adamantite 2.0), so a heavy charge drags.
@export var paddle_accel: float = 900.0
## Seconds the paddle takes to close most of the gap to the mouse (how tightly it follows).
@export var paddle_follow_seconds: float = 0.06
## How much one cell of paddle travel blends the powder in its wake (0 to 1 per cell is
## 1 - exp(-mix_per_cell)).
@export var mix_per_cell: float = 0.6
## Cells of the paddle's recent path that swirl together as it stirs (its wake). Longer carries
## powder further: quicker to even out a charge loaded in two heaps.
@export var wake_length: int = 16
## Cells of powder the paddle drags down a heap per cell it travels, levelling the charge where
## it stirs.
@export var level_cells_per_cell: float = 1.5
## Cells of paddle travel per alloy_stir stamina charge.
@export var stamina_stir_cells: float = 40.0

@export_group("Evenness")
## Evenness (0 = fully separated, 1 = perfectly blended) at or below which the mixing part of
## precision is 0.
@export var evenness_zero: float = 0.75
## Evenness that counts as fully mixed with the best furnace (precision 1.00).
@export var evenness_full_best: float = 0.88
## The same with the worst furnace (precision 0.70): a cruder furnace needs a more even charge.
@export var evenness_full_worst: float = 0.96
## Evenness below which the charge is poured out in streaks and ruined (an F).
@export var fail_evenness: float = 0.3

@export_group("Messages")
## Seconds a warning (crucible full, too tired) stays on the top line.
@export var warning_seconds: float = 2.5

@export_group("Score")
## Share of the step's score that is speed (the core's default is 0.5).
@export var speed_weight: float = 0.3
## Share of the step's score that is precision.
@export var precision_weight: float = 0.7
## Share of precision that comes from the proportions; the rest is from the evenness.
@export var ratio_share_of_precision: float = 0.5

@export_group("Scripted players")
## Typical player: spread (standard deviation) of how far off the target share they let go of a
## bin.
@export var bot_ratio_error: float = 0.06
## Typical player: the evenness they stop stirring at, on average.
@export var bot_stop_evenness: float = 0.9
## Typical player: spread of that.
@export var bot_stop_evenness_spread: float = 0.02
## Typical player: seconds between seeing something and acting on it.
@export var bot_reaction_seconds: float = 0.25


func mix_for(alloy: StringName) -> AlloyingMixDef:
	for m in mixes:
		if m.alloy == alloy:
			return m
	return null


func fill_cells() -> int:
	return bed_columns * fill_rows


func cup_capacity_cells() -> int:
	return maxi(int(fill_cells() * cup_capacity_share), 1)


func capacity_cells() -> int:
	return mini(int(fill_cells() * capacity_share), bed_columns * bed_rows)
