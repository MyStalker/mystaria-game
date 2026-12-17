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
##   shovel power        the shovel's size and how much it carries (as in smelting: a better
##                       shovel is bigger and carries more, so fewer trips)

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

@export_group("Shovel (Stalker, Dec 15 R4)")
## The shovel's physics: the very same shovel as smelting's (its blade, grip, tilt, tip-out and
## grade sizes all come from the smelting settings, so both shovels handle alike). Leave it on
## data/config/crafting/smelting.tres.
@export var shovel_config: SmeltingConfig
## Alloying's shovel holds its grains a little better than the furnace's (Stalker, 2026-12-17:
## "just slightly easier to move metal pieces around in alloying without spilling"): grip x this,
## and the blade pitches x shovel_wobble_scale under a jerk or a hard stop.
@export var shovel_grip_scale: float = 1.2
@export var shovel_wobble_scale: float = 0.8
## Cells of powder the best shovel (power 1.00) carries in one shovelful; times the shovel's power
## (the C shovel, power 0.70, carries 210: 1,050 g against the S shovel's 1,500 g).
@export var shovel_capacity_cells: float = 300.0
## Cells of powder in one grain on the shovel: the grains are what sits on the blade and what the
## scales count as it lands. Every alloy's shares of the fill line (720 cells) are whole grains
## at 15 (Boughsteel 540 + 180, Adamantite 480 + 240).
@export var cells_per_grain: int = 15
## Radius of a grain on the blade, in bench units (the bin is bin_width units wide).
@export var grain_radius: float = 2.0
## Grains a second the shovel takes up while left click is held in a supply. Times the material's
## manipulation_speed (Adamantite 0.5: heavy powder is slower to scoop).
@export var scoop_grains_per_second: float = 30.0

@export_group("Bench layout (bench units, y down; the mixing bin's rim is y 0)")
## Width of the mixing bin; its depth follows from bed_rows / bed_columns.
@export var bin_width: float = 110.0
## The supply tubs, left of the bin: width, depth, gap between them, and where the first one's left
## side and the tubs' rims are.
@export var supply_width: float = 44.0
@export var supply_depth: float = 22.0
@export var supply_gap: float = 10.0
@export var supply_left: float = -112.0
@export var supply_top: float = -10.0
## The measuring cups stand on their scales above the bin: size and where the cups' rims are.
@export var cup_width: float = 28.0
@export var cup_height: float = 30.0
@export var cup_top: float = -82.0
## How far the scale's platform reaches out either side of its cup: grains that hit it bounce back
## to their supply (spilled) instead of falling on into the bin.
@export var scale_overhang: float = 6.0
## The bench floor: grains that fall this far go back to their supply.
@export var floor_y: float = 64.0
## How close the blade may come above the powder in the bin (it never goes into the bin).
@export var bin_clearance: float = 8.0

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
## Seconds a tipped cell takes to fall from a cup into the crucible. Cells in the air are drawn
## but not yet counted on the gauge.
@export var fall_seconds: float = 0.3
## Columns either side of where it lands that a tipped cup's stream (or a grain off the shovel)
## spreads across.
@export var stream_spread_columns: float = 3.0
## Where the outermost cups stand over the bin, as a share of the bin's width in from each wall.
@export var spout_margin_share: float = 0.2
## Cells scooped onto the shovel per alloy_load stamina charge.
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
## Scripted players: how high over a cup's rim they hold the blade's floor to tip it, and over the
## cups they carry it (bench units).
@export var bot_pour_height: float = 22.0
@export var bot_carry_height: float = 30.0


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


## The shovel's physics settings: shovel_config, or smelting's own file if it is not set.
func shovel_settings() -> SmeltingConfig:
	if shovel_config == null:
		shovel_config = load("res://data/config/crafting/smelting.tres") as SmeltingConfig
	return shovel_config


## Depth of the mixing bin in bench units.
func bin_depth() -> float:
	return bin_width * float(bed_rows) / maxf(float(bed_columns), 1.0)


## Bench units per crucible cell.
func cell_units() -> float:
	return bin_width / maxf(float(bed_columns), 1.0)
