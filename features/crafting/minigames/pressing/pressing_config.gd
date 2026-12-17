class_name PressingConfig
extends Resource
## Every number the powder pressing minigame plays by (smithing expansion section 7). The values
## live in res://data/config/crafting/pressing.tres; features/crafting/minigames/pressing/TUNING.md
## explains each one in plain words.
##
## The powder itself is the smelting fire bed's dust simulation (SmeltingFirebox): `tray` holds
## its physics numbers (gravity, grain size, how lumps settle and how the brush shoves them), so
## pressing and smelting share one powder system and can be tuned apart.
##
## Not here, because they belong to someone else:
##   - how much ore a batch takes: the recipe step (inputs, and params.batch_units)
##   - stamina per strike, brush stroke and press: stamina.tres (crush_strike, brush_stroke,
##     press_compress)
##   - tool durability and wear per action: tools.tres
##
## How grade enters (never as a cap on the score, only as harder play):
##   hammer power        how much one strike cracks a lump (more strikes with a worse hammer)
##   hammer precision    nothing since the Dec 15 hammer (there is no sweet spot to narrow)
##   hammer sway         a visible side-to-side drift of the head away from the mouse
##   brush power         how far one brush stroke reaches and how much powder it carries
##   brush sway          a visible bob of the bristles up and down while brushing
##   workbench tolerance nothing: evenness is measured the same on every bench

@export_group("Powder physics")
## The fire bed's physics settings, reused for the die: grain size and count of columns
## (grain_height, dust_columns), how heavy lumps settle (box_gravity, coal_* values), how the
## brush shoves light lumps (brush_shove, brush_jam_overlap), and how much ore one grain of
## powder is (powder_fuel_per_grain). Lump size per unit of ore is coal_radius_per_lump.
@export var tray: SmeltingConfig
## How much taller a column of powder must be than its neighbour before a grain slides off it.
## Higher holds steeper heaps (the fire bed's ash uses 2), so crushed ore stays where it fell until
## it is brushed.
@export var slide_step_grains: int = 4
## Width of the die in tray units (the powder simulation's coordinates).
@export var die_width: float = 100.0
## Empty space above the expected powder level, in tray units, so lumps fit in the die.
@export var die_headroom: float = 26.0
## Physics steps per minigame second (fixed steps, so any game speed plays the same).
@export var physics_steps_per_second: float = 60.0

@export_group("Loading")
## Lumps each unit of ore breaks into when tipped out of the bin. Each lump is a random size
## (below) and the lumps of one ore always add up to one unit.
@export var lumps_per_ore: int = 2
## Smallest and largest share of an even split a lump can be. 0.5 to 1.5: with 2 lumps per ore,
## lumps run from a quarter to three quarters of an ore.
@export var lump_size_min: float = 0.5
@export var lump_size_max: float = 1.5
## How many ore units count as one batch unit (step params batch_units). Bigger crafts (armour)
## take more units; scoring is normalised so the grade does not drop because of the bulk.
@export var ore_per_batch_unit: float = 1.0

@export_group("Crushing")
## Work one full hammer strike does with the best hammer (power 1.00). A lump cracks through
## when the work it has taken reaches its toughness. Scaled by the hammer's power.
@export var strike_work: float = 0.5
## Toughness of a lump of one ore unit. Bigger lumps are tougher: toughness = this x
## (lump size ^ toughness_exponent), so small fragments break in one strike, large lumps in
## several.
@export var toughness_per_unit: float = 2.0
@export var toughness_exponent: float = 0.85
## Radius of the hammer face in tray units: lumps within it (plus half their own radius) are hit.
@export var strike_radius: float = 4.0
## Share of the strike's work a lump at the edge of the face takes (1 = full, at the centre).
@export var glancing_share: float = 0.5
## When a strike does not crack a lump through, a lump at least this big (ore units) sheds a
## chip: chip_share of its ore breaks away, part of it as powder and the rest as a small
## fragment that lands beside it.
@export var chip_min_size: float = 0.25
@export var chip_share: float = 0.2
@export var chip_powder_share: float = 0.3
## When a lump cracks through: this share turns to powder, the rest splits into 2 or 3 pieces.
@export var shatter_powder_share: float = 0.4
## Pieces smaller than this (ore units) are powder: a crack that would leave less than twice
## this turns the whole lump to powder.
@export var min_fragment: float = 0.05
## Speed fragments fly apart at, tray units per second.
@export var scatter_speed: float = 30.0
## Hold-to-charge hammer (CraftHammerCharge in no-overcharge mode, shared with assembly): the
## charge rises to full and holds there; there is no sweet spot and no penalty for holding.
## Seconds from empty to a full charge (the same for every hammer: wind-up plus the swing keep
## the old tempo of a strike, about 0.45 s, so perfect play with the C hammer stays under par).
@export var charge_fill_seconds: float = 0.35
## How much weaker a partial swing is: a release at charge c does c ^ this of a full strike's
## work. 2: half a charge does a quarter of the work.
@export var power_exponent: float = 2.0
## Seconds the hammer takes to swing down after you let go. The strike lands at the end of the
## swing (on the minigame clock, so the speed slider does not change it).
@export var swing_seconds: float = 0.12
## Length of the drawn hammer, hand to head, in tray units (drawing only).
@export var hammer_length: float = 30.0
## How far the hammer head drifts side to side from the mouse at the worst hammer (sway 1), tray
## units. Drawn: the head and its strike circle are where the blow will land, so the player
## leads the target. 0 with the best hammer.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var hammer_sway_max: float = 0.0
## Seconds for one drift back and forth.
@export var hammer_sway_period_seconds: float = 1.1

@export_group("Brushing")
## The bristle head in tray units.
@export var brush_width: float = 10.0
## Thickness of the bristle head. Powder overlapping it is pushed along; powder below it stays,
## so holding the head at the level you want screeds the surface flat.
@export var brush_height: float = 3.0
## The brush moves only with the hand (Stalker, Dec 17): there is no automatic stroke. Every this
## far the head travels sideways (tray units, best brush; scaled by the brush's power) counts as one
## stroke: the brush wears, a stroke's stamina is paid and its carry refills.
@export var brush_reach: float = 12.0
## Grains of powder one stroke can carry with the best brush; the bristles slide over the rest.
## Scaled by the brush's power, so a worse brush needs more strokes to move a heap.
@export var brush_carry_grains: float = 14.0
## Fastest the head follows the hand sideways, tray units a second. A quicker flick is followed over
## a few physics steps (the head still goes exactly as far as the hand), so it sweeps every column
## it crosses instead of jumping over them.
@export var brush_follow_speed: float = 300.0
## Lumps holding more ore than this stop the brush; hammer them first.
@export var brush_push_max_size: float = 0.2
## Columns of the die ahead of the head that pushed powder is spread over.
@export var brush_deposit_columns: float = 1.5
## Largest bob of the bristles up and down (tray units) at the worst brush (sway 1). Drawn, so the
## player can follow it. 0 with the best brush.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var brush_bob_max: float = 0.0
## Seconds for one bob.
@export var brush_bob_period_seconds: float = 0.9

@export_group("Compression")
## Seconds the press takes to come down, hold and lift (Space). Input waits meanwhile.
@export var compress_seconds: float = 1.2
## Share of that time spent coming down (the reading is taken at the bottom).
@export var compress_down_share: float = 0.45

@export_group("Scoring")
## Grains a column may be above or below the average and still count as even (the powder is
## grains, so a perfect spread is never exact).
@export var even_tolerance_grains: float = 1.0
## Average unevenness (share of the average height, past the tolerance) that scores 0 precision.
## 0.25: columns a quarter off on average.
@export var unevenness_for_zero: float = 0.25
## Precision lost per share of the ore still in lumps (1.0: 10% of the ore left in lumps costs 10
## points... times this). Coarse lumps crack the compact.
@export var coarse_penalty: float = 2.5
## Par time per batch unit, in minigame seconds. Speed = (this x batch units) / time taken, so a
## bigger batch gets proportionally longer. Keep recipe par_seconds equal to this x batch_units.
@export var par_seconds_per_unit: float = 10.0
## Score split. Evenness is the main thing.
@export var speed_weight: float = 0.3
@export var precision_weight: float = 0.7

@export_group("Scripted players")
## Seconds a typical player takes to notice and react.
@export var bot_reaction_seconds: float = 0.35
## Typical player's aim error with the hammer, tray units (standard deviation).
@export var bot_aim_error: float = 2.0
## How early a typical player lets go of the hammer, share of a full charge (standard deviation;
## the hammer cannot be overcharged, so only early releases cost anything).
@export var bot_timing_error: float = 0.1
## Typical player's error holding the brush at the level, in grains (standard deviation).
@export var bot_level_error: float = 0.7
## Typical player's mouse speed while brushing, tray units per second.
@export var bot_brush_speed: float = 40.0
## Share of the hammer's drift a typical player allows for when aiming (the perfect player, all).
@export var bot_sway_follow: float = 0.5
## Evenness (precision) a typical player is happy with after a press.
@export var bot_accept_evenness: float = 0.85
## Most leveling passes a typical player makes before taking the compact out anyway.
@export var bot_max_passes: int = 4
