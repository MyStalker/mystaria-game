class_name CastingConfig
extends Resource
## Every number the casting minigame plays by (BLACKSMITHING_DESIGN.md section 9.2).
## Edit res://data/config/crafting/casting.tres; TUNING.md in this folder explains each value.
##
## Distances are in bench pixels: the bench is drawn 1280 wide and 620 tall and scaled to fit the
## screen, so a value here looks the same at any window size.
##
## Tool and station grade only ever makes clean play harder (less forgiving fill line, more
## stream sway, slower tongs). It never lowers the best possible score.

@export_group("Score")
## Share of the step score from speed (par time / time taken). Casting leans to precision.
@export_range(0.0, 1.0) var speed_weight: float = 0.4
## Share of the step score from precision (metal in the moulds, fills on the line).
@export_range(0.0, 1.0) var precision_weight: float = 0.6
## Inside precision: share that comes from how much of the poured metal landed in the moulds.
@export_range(0.0, 1.0) var landed_weight: float = 0.5
## Inside precision: share that comes from how close each mould is to its line.
@export_range(0.0, 1.0) var fill_weight: float = 0.5

@export_group("Metal and freezing")
## Seconds from the first pour until the metal is too cold to pour. The heat gauge runs from the
## material's pour_max down to pour_min (Boughsteel 1,400 to 1,250) over this time.
@export var freeze_seconds: float = 30.0
## While trickling below ideal_flow_min the metal chills this many times faster.
@export var chill_cooling_factor: float = 2.0
## Spare metal in the crucible, as a share of one mould per mould (0.4 = 2.8 moulds' worth for
## two moulds). Spill too much and it runs out.
@export var spare_metal_share: float = 0.4

@export_group("Pouring")
## How far (0 to 1) the crucible must tip before metal reaches the lip.
@export_range(0.0, 0.9) var pour_start_tilt: float = 0.2
## Mould fills per second at full flow (1.0 = one whole mould, to the line, per second).
@export var pour_rate: float = 0.36
## Flow (0 to 1) below this trickles and chills the metal.
@export_range(0.0, 1.0) var ideal_flow_min: float = 0.4
## Flow above this splashes metal out of the mould.
@export_range(0.0, 1.0) var ideal_flow_max: float = 0.7
## Share of the stream that splashes out at full flow; it grows from 0 at ideal_flow_max.
@export_range(0.0, 1.0) var splash_share_at_full_flow: float = 0.6
## Bench pixels the mouse is dragged down, with the button held, to tip the crucible fully.
@export var tilt_drag_px: float = 220.0

@export_group("Moulds")
## How far from the line (share of a full mould) still counts as perfect, with the best moulds.
@export var fill_tolerance_best: float = 0.05
## The same with the worst moulds (Low casting bench). The band on the mould shrinks to show it.
@export var fill_tolerance_worst: float = 0.03
## How far beyond the perfect band a fill must be for that mould's line score to reach zero.
@export var fill_error_for_zero: float = 0.08
## Below this fill a billet is not usable: a mould still under it when the metal freezes or runs
## out is an F.
@export_range(0.0, 1.0) var min_fill: float = 0.8
## A mould holds this much before it overflows (1.0 is the line).
@export var brim_fill: float = 1.2
## Width of each mould's mouth, in bench pixels.
@export var mould_mouth_width: float = 40.0
## Distance between the two mould centres, in bench pixels.
@export var mould_spacing: float = 320.0

@export_group("Stream and sway")
## Width of the stream at full flow, in bench pixels (it thins as the flow drops).
@export var stream_width_at_full_flow: float = 18.0
## Side-to-side stream sway with the worst crucible, in bench pixels (none with the best). It is
## drawn: the stream visibly swings and brackets under it show its reach.
@export var stream_sway_max: float = 20.0
## Seconds for one main swing of the stream. A smaller second swing (a third as long, a third as
## wide) rides on it so it does not feel mechanical. Both are smooth and fully visible.
@export var stream_sway_period: float = 1.7

@export_group("Tongs")
## How quickly the crucible follows the mouse sideways, per second, with the best tongs.
@export var aim_follow_best: float = 14.0
## The same with the worst tongs: a cruder grip lags, so moves need leading.
@export var aim_follow_worst: float = 5.0
## How quickly the tilt follows the drag, per second, with the strongest tongs.
@export var tilt_follow_best: float = 6.0
## The same with the weakest tongs: slower to tip and slower to right the crucible again.
@export var tilt_follow_worst: float = 3.0

@export_group("Finishing")
## Seconds both moulds must sit inside or above their band with nothing pouring before the step
## ends by itself. Space ends it earlier once both are past min_fill.
@export var settle_seconds: float = 0.6

@export_group("Sound")
## Seconds between glugs at full flow and at the thinnest trickle.
@export var glug_interval_fast: float = 0.16
@export var glug_interval_slow: float = 0.42

@export_group("Scripted typical player (tests only)")
## Seconds the typical player takes to react to what it sees (fill near the line, a move done).
@export var bot_reaction_seconds: float = 0.25
## Size of the typical player's wandering aim error, in bench pixels.
@export var bot_aim_error_px: float = 10.0
## Share of the visible sway the typical player manages to steer against (1 = all of it).
@export_range(0.0, 1.0) var bot_sway_counter_share: float = 0.5
## How far off the typical player's chosen flow is (0 to 1 scale, one standard deviation).
@export var bot_flow_error: float = 0.12
## The typical player eases off when a mould reaches this fill, and aims to stop at the line.
@export var bot_ease_off_fill: float = 0.85
## How far from the line the typical player tends to let go (share of a mould, one standard
## deviation).
@export var bot_stop_error: float = 0.06


## The fill tolerance for moulds of a given precision implement.
func fill_tolerance(mould: CraftImplement) -> float:
	return mould.by_precision(fill_tolerance_best, fill_tolerance_worst)
