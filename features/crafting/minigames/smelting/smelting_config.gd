class_name SmeltingConfig
extends Resource
## Every number the smelting minigame plays by (BLACKSMITHING_DESIGN.md section 9.1). The values
## live in res://data/config/crafting/smelting.tres; features/crafting/minigames/smelting/TUNING.md
## explains each one in plain words.
##
## Not here, because they belong to someone else:
##   - the melting band and ideal temperature: the material (materials.tres: smelt_band_min,
##     smelt_band_max, smelt_ideal; Boughsteel 1250 / 1400 / 1325)
##   - heat loss and the hottest the furnace can get: the furnace tier (stations.tres:
##     furnace_heat_loss_per_second, furnace_max_temperature)
##   - par time: the recipe step (data/recipes/boughsteel_billets.tres, 30 s)
##   - stamina per pump, scoop and lump: stamina.tres (bellows_pump, ash_scoop, add_fuel)
##
## How grade enters (never as a cap on the score, only as harder play):
##   bellows power        heat per pump (40 at grade S / High, 28 at C / Low)
##   furnace + bellows precision (their average)  width of the ideal zone, and the draught sway
##   shovel power         ash cleared per scoop
##   shovel precision     how far the shovel swings across the ash door (off-centre scoops spill)

@export_group("Heat")
## Furnace temperature when the step begins. The furnace is already lit and warm; the charge is
## cold. Lower means a longer heat-up before the melt bar starts to fill.
@export var start_temperature: float = 1000.0
## Degrees one pump adds with the best bellows (power 1.00), a clean fire bed and no ash.
## Scaled by the bellows' power, so grade C / Low bellows add 28.
@export var heat_per_pump: float = 40.0
## Seconds one bellows stroke takes. A press during a stroke is remembered and pumps again as
## soon as the stroke ends (one at most), so mashing Space does not add heat faster.
@export var pump_stroke_seconds: float = 0.35
## Seconds over which one pump's heat reaches the charge, with the best bellows (precision 1.00).
## This is "how evenly a pump heats" from the station table.
@export var heat_arrival_seconds_best: float = 0.35
## The same with the worst bellows (precision 0.70): the heat comes in later and more spread out,
## so it is easier to overshoot. The thermometer shows a hollow marker where the heat already on
## its way will take the furnace, so the player can allow for it.
@export var heat_arrival_seconds_worst: float = 2.2
## Degrees either side of the ideal temperature that count as "ideal", with the best furnace
## and bellows. Scaled by the average of their precision: 30 at High, 21 at Low.
@export var ideal_half_width: float = 30.0
## Largest draught swing in degrees, at the worst precision (Low furnace and bellows). The
## draught pushes the temperature up and down slowly; it is drawn as a needle on the chimney
## and an arrow by the thermometer, so the player can pump against it. 0 at High.
@export var draught_sway_max: float = 12.0
## Seconds for one full swing of the draught.
@export var draught_period_seconds: float = 7.0
## Lowest temperature shown on the thermometer.
@export var display_min_temperature: float = 800.0
## The thermometer shows this many degrees above the band (or up to the furnace's maximum, if
## lower), so the band is drawn the same size whatever the furnace.
@export var display_headroom_degrees: float = 200.0
## The furnace never cools below this (its walls stay warm).
@export var ambient_temperature: float = 300.0

@export_group("Fuel")
## Lumps of coal burning in the fire bed when the step begins (from the recipe's 3 coal; the
## rest of the coal goes into the steel as carbon). Too few to finish, so at least one lump has
## to be added during a normal run.
@export var start_fuel_lumps: float = 2.0
## Most coal the fire bed holds. Clicking the coal pile when it is full does nothing.
@export var fuel_bed_max_lumps: float = 3.0
## Seconds one lump lasts at the ideal temperature. It burns faster when hotter, slower when
## colder (in proportion to the temperature).
@export var coal_burn_seconds: float = 12.0
## Burn rate never falls below this share of the normal rate, however cold the furnace is.
@export var min_burn_share: float = 0.25
## Below this much coal in the bed, the fire weakens and each pump adds proportionally less heat.
@export var full_fire_lumps: float = 1.0
## Below this much coal, the fuel gauge flashes and a sputter warns the player.
@export var fuel_low_warning_lumps: float = 0.6
## Degrees a fresh cold lump knocks off the furnace temperature.
@export var coal_chill: float = 15.0

@export_group("Ash")
## Ash made by each lump that burns away.
@export var ash_per_coal: float = 1.0
## Share of pump strength lost per unit of ash in the furnace (8% each, so 5 ash = 40% weaker).
@export var airflow_loss_per_ash: float = 0.08
## The most ash the furnace holds.
@export var ash_max: float = 5.0
## Ash already in the furnace when the step begins.
@export var start_ash: float = 0.5
## Ash one well-aimed scoop removes with the best shovel. Scaled by the shovel's power (0.7 at
## grade C), so a worse shovel needs more scoops.
@export var ash_per_scoop: float = 1.0
## Seconds one scoop takes. Clicks during a scoop are ignored.
@export var scoop_seconds: float = 0.5
## Degrees opening the ash door lets out, per scoop.
@export var ash_door_chill: float = 10.0
## Share of a scoop spilled back when the shovel is at the far end of its swing. A worse shovel
## swings further across the ash door (it is drawn); clicking when it is over the centre mark
## spills nothing. The grade S shovel does not swing.
@export_range(0.0, 1.0) var shovel_spill_max: float = 0.5
## Seconds for one full swing of the shovel across the ash door.
@export var shovel_swing_period_seconds: float = 1.4

@export_group("Melting")
## Seconds of melting at the ideal temperature per billet in the charge. The smelt step's
## `charge_billets` (2) multiplies it: 2 x 11 = 22 s of the 30 s par.
@export var melt_seconds_per_billet: float = 11.0
## Melting speed at the very edge of the band, as a share of the speed inside the ideal zone. It
## rises in a straight line to full speed at the edge of the ideal zone. Outside the band the
## melt bar does not move.
@export_range(0.0, 1.0) var melt_rate_at_band_edge: float = 0.2

@export_group("Scoring")
## Precision credit for a second: 1 inside the ideal zone, falling in a straight line to 0 this
## many degrees beyond its edge (and 0 anywhere outside the band). Measured from the moment the
## furnace first reaches the band until the melt completes.
@export var credit_falloff_degrees: float = 10.0
## Each second above the band takes this many seconds' worth of credit away.
@export var overheat_penalty: float = 2.0

@export_group("Failure")
## Total seconds above the band before the charge burns (an F). The burn meter does not drain.
@export var burn_seconds_to_fail: float = 4.0

@export_group("Scripted typical player (tests only)")
## How late the typical player reacts to what the thermometer shows, in seconds.
@export var bot_reaction_seconds: float = 0.3
## How far off the typical player's reading of the thermometer is, in degrees (each new reading
## is off by up to this much either way).
@export var bot_reading_error: float = 14.0
## How often the typical player takes a fresh look at the thermometer, in seconds.
@export var bot_reading_interval: float = 0.5
## How far from the centre mark the typical player clicks the swinging shovel, as a share of
## its swing (0 = always dead centre, 1 = anywhere).
@export_range(0.0, 1.0) var bot_shovel_aim_error: float = 0.6
## Seconds the typical player takes to notice the fuel or ash needs seeing to.
@export var bot_chore_delay: float = 1.0
## Seconds the typical player stops pumping around each click on the coal pile or ash door (the
## hand is on the mouse, the eyes are off the thermometer).
@export var bot_chore_seconds: float = 0.8
