class_name AssemblyFit
extends Resource
## How one way of putting a head on a handle behaves (BLACKSMITHING_DESIGN.md section 9.5).
## Two fits exist, picked per recipe step by its "fit" setting:
##   haft  the head has an eye (a hole). The handle passes through it and its swelled end is
##         driven into the tapered eye until it locks. Pickaxes and hammers.
##   tang  the blade ends in a tapered spike. A handle with a metal ferrule round its mouth is
##         driven down onto the spike until the ferrule meets the blade's shoulder. Shovels,
##         chisels, files and knives.
## Grade never lowers the best score: a worse hammer drives less per blow, a worse workbench
## straightens less per clean blow.

## Shown on the minigame ("Haft: handle through the eye").
@export var display_name: String = "Haft"
## One plain sentence on what the player is doing, shown under the title.
@export_multiline var blurb: String = ""
## What the review card says when the handle splits.
@export var split_text: String = "The handle split."

@export_group("Driving")
## Share of the full seating depth a full blow drives with the best hammer (grade S).
@export_range(0.05, 1.0) var seat_per_blow_best: float = 0.3
## The same with the worst hammer (grade C). Fewer is not harder to score, only more blows.
@export_range(0.05, 1.0) var seat_per_blow_worst: float = 0.21
## How far either side of perfectly seated still counts as perfect (0.04 = 4 % of the depth).
## The step ends as soon as the handle is this close to home.
@export_range(0.0, 0.2) var seat_tolerance: float = 0.04
## Driven this far past home (share of the depth) scores no precision for the seat.
@export_range(0.05, 1.0) var overshoot_for_zero: float = 0.3
## How much of the precision the seat can cost at most.
@export_range(0.0, 1.0) var overshoot_weight: float = 0.6

@export_group("Straightness")
## Degrees the handle leans per handle-width a shaking hammer lands off centre.
@export var tilt_degrees_per_offset: float = 9.0
## Lean (degrees) that still counts as straight.
@export var tilt_tolerance_degrees: float = 2.0
## Lean (degrees) that scores no precision for straightness.
@export var tilt_for_zero_degrees: float = 12.0
## How much of the precision the lean can cost at most.
@export_range(0.0, 1.0) var tilt_weight: float = 0.5
## Share of the lean a clean blow (released in the sweet spot) takes out, on a High workbench.
@export_range(0.0, 1.0) var straighten_best: float = 0.6
## The same on a Low workbench.
@export_range(0.0, 1.0) var straighten_worst: float = 0.45

@export_group("Bending and aim")
## Lean (degrees) the handle starts with, either way (a random amount up to this).
@export var start_bend_degrees: float = 3.0
## Every blow bends the handle a little more, a random amount up to this many degrees either way.
## It fades as the handle goes home (see bend_fade_with_seat), so the last blows bend it least.
@export var bend_per_blow_degrees: float = 3.0
## Share of bend_per_blow_degrees that is gone once the handle is fully home (0.8: a blow at
## home bends a fifth as much as the first).
@export_range(0.0, 1.0) var bend_fade_with_seat: float = 0.8
## How far (in handle widths) the hammer may land from the top of the leaning handle and still
## hit square, with the best hammer (grade S). A square blow in the sweet spot straightens it.
@export var square_tolerance_widths: float = 0.08
## The same with the worst hammer (grade C): a cruder face has less margin.
@export var square_tolerance_widths_worst: float = 0.05
## Degrees a blow pushes the handle per handle width it lands beyond square, away from the side
## it hit: hit the far side and it swings back past straight (overcorrected), hit the near side
## and it leans further.
@export var push_degrees_per_width: float = 20.0
## Handle widths off square at which a blow fully glances (and loses glance_drive_loss).
@export var glance_widths: float = 0.6

@export_group("Splitting")
## Split added by a blow at full overcharge (scaled down for smaller overcharges). At 1.0 the
## handle splits and the step is an F.
@export var split_per_overcharged_blow: float = 0.3
## Split added per share of the depth driven past the tolerance (driving past home crushes and
## splits the wood).
@export var split_per_overshoot: float = 1.5
## Precision lost per unit of split that did not break the handle (0.5: half split costs 0.25).
@export var split_precision_weight: float = 0.5
