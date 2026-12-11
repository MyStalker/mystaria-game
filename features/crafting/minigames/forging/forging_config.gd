class_name ForgingConfig
extends Resource
## Every number in the forging minigame (BLACKSMITHING_DESIGN.md section 9.3). The values live in
## res://data/config/crafting/forging.tres; TUNING.md in this folder explains them in plain words.
## Nothing here lowers a score because of a tool's grade: grade only makes clean play harder.

@export_group("Shape")
## Workpiece columns. Every shape below must be this many characters wide.
@export var grid_columns: int = 14
## Workpiece rows. Every shape below must have this many lines.
@export var grid_rows: int = 8
## Target shapes by name (the forge step's "shape" setting picks one). One line per row:
## "." empty anvil, "#" part of the shape, "B" part of the shape where the hot billet starts.
@export var shapes: Dictionary[StringName, String] = {}
## Shape used when a step names none or names one that is not listed.
@export var fallback_shape: StringName = &"pickaxe_head"
## Extra metal in the billet beyond what the shape needs, as a share (0.08 = 8 % spare). The
## spare is pushed off the end of the piece and cut away with the chisel.
@export_range(0.0, 0.5) var billet_spare_share: float = 0.08
## How thick a finished cell is. Metal above this in a cell is "excess" that a hammer can push on.
@export var flat_thickness: float = 1.0

@export_group("Scoring")
## Shape match that scores full precision (0.97 = 97 %).
@export_range(0.0, 1.0) var match_for_full_precision: float = 0.97
## Shape match that scores zero precision. Pressing Done below this is an F (nowhere near the shape).
@export_range(0.0, 1.0) var match_for_zero_precision: float = 0.70
## Precision lost per share of the needed metal that the chisel cut away (1.0: cutting 10 % of the
## shape's metal costs another 0.10 precision on top of the worse match).
@export var cut_needed_penalty: float = 1.0
## Cutting the piece below this share of the metal the shape needs is an F.
@export_range(0.0, 1.0) var min_mass_share: float = 0.85
## Match at which the rising chime plays.
@export_range(0.0, 1.0) var chime_match: float = 0.90

@export_group("Blows")
## Metal one hammer blow moves, in cells, at power 1.00 with a standard (Boughsteel) hammer on
## hot metal. Scaled by the hammer's grade power and its material's force, so a grade C hammer
## needs about 4 blows for every 3.
@export var metal_moved_per_blow: float = 1.8
## Metal one chisel blow cuts away, in cells, at power 1.00 with a standard chisel. Scaled the
## same way.
@export var metal_cut_per_blow: float = 1.0
## Aiming closer than this to a cell's centre (in cells) spreads its excess four ways; further out
## pushes it toward the side you hit.
@export_range(0.0, 0.5) var spread_zone_cells: float = 0.12
## Materials whose "area" is at least this hit three cells side by side (heavy tools).
@export var wide_area_from: float = 1.4

@export_group("Timing ring")
## Seconds the ring takes to close for light, standard and heavy tools. Heavier tools swing slower.
@export var ring_close_seconds_light: float = 0.38
@export var ring_close_seconds_standard: float = 0.45
@export var ring_close_seconds_heavy: float = 0.60
## How long around the ring's closing counts as "on time", with the best anvil (S / High).
@export var timing_window_best: float = 0.20
## The same with the worst anvil (C / Low). A tighter ring, never a lower best score.
@export var timing_window_worst: float = 0.14
## Share of a full blow a badly mistimed click still moves (a click right on the closing moves
## all of it). Timing never moves where the blow lands: only the steady sway below does that.
@export_range(0.0, 1.0) var mistimed_power_share: float = 0.5
## How far outside the on-time window (in seconds) a click has to be to drop to the share above.
## Closer misses lose proportionally less.
@export var mistimed_full_offset_seconds: float = 0.15

@export_group("Sway")
## How far (in cells) the landing point sways from the aim with the worst (grade C) tool, at the
## widest point of its figure 8. Grade S tools do not sway at all; B and A fall in between.
@export var sway_cells_worst: float = 0.6
## Speed the landing point travels along its figure 8, in cells per second. The same for every
## tool: a worse tool only traces a bigger 8, so it takes longer to go round.
@export var sway_speed_cells_per_second: float = 0.5

@export_group("Heat")
## Temperature the piece starts at. 0 = the top of the material's working band.
@export var start_temperature: float = 0.0
## Seconds from the top of the working band to the bottom, at a High forge.
@export var cool_seconds_high: float = 15.0
## The same at a Low forge (it holds heat less well).
@export var cool_seconds_low: float = 12.0
## Seconds a reheat takes from the bottom of the band to the top, at a High forge.
@export var reheat_seconds_high: float = 2.0
## The same at a Low forge.
@export var reheat_seconds_low: float = 2.5
## Seconds the tongs take to carry the piece into the fire while Space is held (and back out
## when it is let go).
@export var tongs_seconds: float = 1.0
## Leaving the piece in the fire longer than this burns it (an F).
@export var burn_seconds_in_forge: float = 5.0
## How much a blow moves below the working band: at the material's "half" temperature it moves
## this share, falling to nothing as far below again.
@export_range(0.0, 1.0) var cold_share_at_half: float = 0.5

@export_group("Strain")
## Seconds in the fire that take strain from empty to full.
@export var strain_full_seconds: float = 3.2
## Strain above this share (0.75 = 75 %) damages the piece.
@export_range(0.0, 1.0) var strain_limit: float = 0.75
## Precision lost per second while strain is above the limit.
@export var strain_damage_per_second: float = 0.25
## How much faster strain falls than heat, out of the fire (2 = twice as fast: strain falls the
## whole bar in half the time the piece takes to cool through its working band).
@export var strain_fall_vs_heat: float = 2.0

@export_group("Light tools on hot work")
## Seconds of contact one blow counts for a tool that is not safe on hot work (Trufula).
@export var hot_contact_seconds_per_blow: float = 0.25
## How much wider a scorched tool sways, at the point it ignites (1.0 = twice).
@export var scorch_offset_growth: float = 1.0

@export_group("Tool rack")
## On the bench and in practice, offer all three weights of hammer and chisel at the kit's grade,
## so the light and heavy tools can be tried before Rascal owns them.
@export var practice_offers_all_weights: bool = true

@export_group("Scripted players")
## Typical player: how far the aim lands from where they meant, in cells (one standard deviation).
@export var typical_aim_error_cells: float = 0.08
## Typical player: how far a click lands from the ring's closing, in seconds (one standard deviation).
@export var typical_timing_error_seconds: float = 0.11
## Typical player: how far from a cell's centre they aim to push it (in cells).
@export var typical_aim_lean_cells: float = 0.33
## Typical player: seconds of thought before each blow; the blow falls on the first closing after it.
@export var typical_think_seconds: float = 0.5
## Typical player: after this many par times they press Done if the piece would pass.
@export var typical_give_up_par_multiple: float = 2.5
## Typical player: share of the visible sway they steer against (1 = all of it).
@export_range(0.0, 1.0) var typical_sway_tracking: float = 0.7
## Typical player: how far below the working band they let the piece cool before reheating.
@export var typical_reheat_late_degrees: float = 40.0


## The rows of a shape, padded or cut to the grid size.
func shape_rows(shape: StringName) -> PackedStringArray:
	var text: String = shapes.get(shape, shapes.get(fallback_shape, ""))
	var rows := PackedStringArray()
	for line in text.split("\n", false):
		var row := line.strip_edges()
		if row.is_empty():
			continue
		rows.append(row.rpad(grid_columns, ".").substr(0, grid_columns))
	while rows.size() < grid_rows:
		rows.append(".".repeat(grid_columns))
	return rows.slice(0, grid_rows)


func ring_close_seconds(weight_class: StringName) -> float:
	match weight_class:
		&"light": return ring_close_seconds_light
		&"heavy": return ring_close_seconds_heavy
	return ring_close_seconds_standard
