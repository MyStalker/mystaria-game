class_name CastingConfig
extends Resource
## Every number the casting minigame plays by (BLACKSMITHING_DESIGN.md section 9.2, reworked to a
## top-down mould after Stalker's playtest). Edit res://data/config/crafting/casting.tres;
## TUNING.md in this folder explains each value.
##
## Distances are in bench pixels: the bench is drawn 1280 wide and 620 tall and scaled to fit the
## screen, so a value here looks the same at any window size. Metal is measured in "depth units":
## a thin cell holds 1, a medium cell 2, a thick cell 3.
##
## Tool and station grade only ever makes clean play harder (less forgiving fill band, more
## stream sway, slower tongs). It never lowers the best possible score.

@export_group("Score")
## Share of the step score from speed (par time / time taken). Casting leans to precision.
@export_range(0.0, 1.0) var speed_weight: float = 0.4
## Share of the step score from precision (metal in the moulds, every cell full).
@export_range(0.0, 1.0) var precision_weight: float = 0.6
## Inside precision: share that comes from how much of the poured metal stayed in the moulds.
@export_range(0.0, 1.0) var landed_weight: float = 0.5
## Inside precision: share that comes from how full every cell of each mould is.
@export_range(0.0, 1.0) var fill_weight: float = 0.5
## Share of the poured metal wasted (splashed, spilled over or missed) at which the "metal kept"
## part of precision reaches zero. 0.3 = wasting a tenth of the metal costs a third of that part.
@export_range(0.01, 1.0) var waste_for_zero: float = 0.3

@export_group("Metal and freezing")
## Seconds from the first pour until the metal is too cold to pour. The heat gauge runs from the
## material's pour_max down to pour_min (Boughsteel 1,400 to 1,250) over this time.
@export var freeze_seconds: float = 30.0
## Flow (0 to 1) below this is a trickle that chills the metal.
@export_range(0.0, 1.0) var trickle_flow: float = 0.15
## While trickling the metal chills this many times faster.
@export var chill_cooling_factor: float = 2.0
## Spare metal in the crucible, as a share of the moulds' total (0 = exactly what they hold, 0.4 =
## 1.4 times). At 0 every drop splashed, spilled or missed is metal a mould will lack, and the
## crucible can run dry before the last mould is full.
@export var spare_metal_share: float = 0.0

@export_group("Pouring (W faster, S slower)")
## Depth units per second at full flow.
@export var pour_rate: float = 22.0
## How fast holding W or S changes the flow, per second, with the strongest tongs (0 to 1 scale).
@export var flow_ramp_best: float = 2.4
## The same with the weakest tongs: slower to speed up and slower to stop.
@export var flow_ramp_worst: float = 1.4
## The fastest flow a cell takes without splashing is its depth times this (thin 0.3, medium
## 0.6, thick 0.9 at the default). Faster than that, metal splashes out over the mould face.
@export var safe_flow_per_depth: float = 0.3
## Share of the stream that splashes for every 0.1 of flow above the cell's safe flow.
@export var splash_per_tenth_over: float = 0.12
## Most of the stream that can splash out at once.
@export_range(0.0, 1.0) var splash_share_max: float = 0.8

@export_group("Metal spreading")
## How quickly molten metal levels out between neighbouring cells (higher = runnier). Kept low
## (thick metal): a cell fills mainly when the stream is poured right into it, so the stream has
## to be moved over the mould. A fast pour piles up under the stream before it spreads; near the
## top that pile spills over.
@export var spread_rate: float = 18.0
## How far above the mould face (depth units) the metal can bulge before it spills over.
@export var meniscus: float = 0.12

## Share of a cell's depth that stays put: only metal above this level runs on into the
## neighbours (0 = all of it can run off, 0.85 = the poured cell keeps 85 % of its depth to
## itself). High values mean each cell has to be poured into directly.
@export_range(0.0, 1.0) var spread_keep_share: float = 0.85

@export_group("Moulds")
## Size of one mould cell on the bench, in pixels.
@export var cell_px: float = 28.0
## Gap between moulds, in bench pixels.
@export var mould_gap: float = 80.0
## How far from full (share of the mould's cells) still counts as perfect, with the best moulds.
@export var fill_tolerance_best: float = 0.05
## The same with the worst moulds (Low casting bench). The band on the fill bar shrinks to show it.
@export var fill_tolerance_worst: float = 0.03
## How far beyond the perfect band a fill must be for that mould's fill score to reach zero.
@export var fill_error_for_zero: float = 0.08
## Below this fill the casting is not usable: a mould still under it when the metal freezes or
## runs out is an F.
@export_range(0.0, 1.0) var min_fill: float = 0.8

@export_group("Stream and sway")
## Width of the stream at full flow, in bench pixels (it thins as the flow drops).
@export var stream_width_at_full_flow: float = 16.0
## Stream sway with the worst crucible, in bench pixels (none with the best). It is drawn: the
## stream visibly drifts and a ring around the spout shows its reach.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var stream_sway_max: float = 0.0
## Seconds for one sideways swing of the stream. It also bobs up and down half as far, twice as
## often, so it traces a figure of eight.
@export var stream_sway_period: float = 1.7

@export_group("Tongs")
## How quickly the crucible follows the mouse, per second, with the best tongs.
@export var aim_follow_best: float = 14.0
## The same with the worst tongs: a cruder grip lags, so moves need leading.
@export var aim_follow_worst: float = 5.0
## For materials heavier than Boughsteel: the crucible's top acceleration (px per second squared,
## divided by the material's mass multiplier). Boughsteel follows the mouse as before.
@export var heavy_aim_accel: float = 2600.0

@export_group("Grading")
## Precision (accuracy) needed for an S, on top of the S score. Below it the step is capped at A.
@export_range(0.0, 1.0) var s_min_precision: float = 0.98

@export_group("Finishing")
## Seconds every mould must sit inside its band with nothing pouring before the step ends by
## itself. Space ends it earlier once every mould is past min_fill.
@export var settle_seconds: float = 0.6

@export_group("Sound")
## Seconds between glugs at full flow and at the thinnest trickle.
@export var glug_interval_fast: float = 0.16
@export var glug_interval_slow: float = 0.42

@export_group("Scripted typical player (tests only)")
## Seconds the typical player takes to react to what it sees.
@export var bot_reaction_seconds: float = 0.25
## Size of the typical player's wandering aim error, in bench pixels.
@export var bot_aim_error_px: float = 7.0
## Share of the visible sway the typical player manages to steer against (1 = all of it).
@export_range(0.0, 1.0) var bot_sway_counter_share: float = 0.5
## How far off the typical player's chosen flow is (0 to 1 scale, one standard deviation).
@export var bot_flow_error: float = 0.1
## The typical player eases off when a mould holds this share of its metal.
@export var bot_ease_off_fill: float = 0.8
## How far from full the typical player tends to stop (share of a mould, one standard deviation).
@export var bot_stop_error: float = 0.05


## The fill tolerance for moulds of a given precision implement.
func fill_tolerance(mould: CraftImplement) -> float:
	return mould.by_precision(fill_tolerance_best, fill_tolerance_worst)


## The fastest flow a cell of this depth takes without splashing.
func safe_flow(depth: int) -> float:
	return clampf(depth * safe_flow_per_depth, 0.0, 1.0)
