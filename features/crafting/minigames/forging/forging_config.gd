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

@export_group("Cast pieces")
## How full the thin edges of a cast piece start (share of flat), from the worst casting to the
## best. The rest of the metal sits in the thick body, waiting to be pushed out. Keep even the
## best casting under match_for_zero_precision, or Done on a raw casting would pass.
@export var cast_fill_thin_worst: float = 0.2
@export var cast_fill_thin_best: float = 0.5
## The same for shape cells right next to the body.
@export var cast_fill_near_worst: float = 0.5
@export var cast_fill_near_best: float = 0.75
## How evenly a casting of no known grade (bench, practice) filled out, 0 to 1.
@export_range(0.0, 1.0) var cast_evenness_unknown: float = 0.5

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

@export_group("Charge")
## Seconds of holding the left mouse button that take the hammer from empty to a full charge,
## for light, standard and heavy tools. Heavier tools wind up slower.
@export var charge_seconds_light: float = 0.5
@export var charge_seconds_standard: float = 0.6
@export var charge_seconds_heavy: float = 0.8
## Centre of the sweet spot on the charge bar (0.75 = three quarters full).
@export_range(0.0, 1.0) var sweet_centre: float = 0.75
## Half the sweet spot's width with the best anvil (S / High): 0.10 means 65 % to 85 %.
@export_range(0.0, 0.5) var sweet_half_width_best: float = 0.10
## The same with the worst anvil (C / Low). A narrower spot, never a lower best score.
@export_range(0.0, 0.5) var sweet_half_width_worst: float = 0.06
## How far (in cells) the hammer rattles when held to a full charge. It starts as soon as the
## charge passes the sweet spot and grows from there.
@export var overcharge_shake_cells: float = 0.6
## Seconds between rattle jumps (small = a fast, random shake).
@export var overcharge_shake_interval: float = 0.03

@export_group("Sway")
## How far (in cells) the landing point sways either side of the aim along its figure 8, by the
## tool's grade. The 8 is half as tall as it is wide. Grade S tools do not sway at all.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var sway_cells_c: float = 0.0
@export var sway_cells_b: float = 0.0
@export var sway_cells_a: float = 0.0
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
## How fast the piece actually loses heat, as a multiple of the cool_seconds rates above
## (0.5 = half as fast, Stalker's Dec 15 playtest). The strain bar still falls on the
## cool_seconds timing, so only the heat changes.
@export var heat_loss_multiplier: float = 0.5
## Seconds a reheat takes from the bottom of the band to the top, at a High forge.
@export var reheat_seconds_high: float = 1.0
## The same at a Low forge.
@export var reheat_seconds_low: float = 1.25
## Seconds the tongs take to carry the piece into the fire while Space is held (and back out
## when it is let go).
@export var tongs_seconds: float = 1.0
## Leaving the piece in the fire longer than this burns it (an F). 0 = never (the default since
## Dec 17: no hard time limits; strain is the soft cost of a long visit).
@export var burn_seconds_in_forge: float = 0.0
## How much a blow moves below the working band: at the material's "half" temperature it moves
## this share, falling to nothing as far below again.
@export_range(0.0, 1.0) var cold_share_at_half: float = 0.5

@export_group("Piece art")
## Painted art for a shape's finished piece (shape name to texture path), drawn over the work
## cells and registered to the target outline: fitted to the outline's width, centred on it.
## It fades in as the match rises and takes the metal's heat colour. Shapes without art keep
## the cells alone.
@export var piece_art: Dictionary = {&"pickaxe_head": "res://assets/ui/forging/forge_piece_pickaxe_head.png"}
## Where a shape's art sits on the grid, in cells (x, y, width, height), when its outline was
## traced from the art itself (tools/art/trace_forge_outline.py). Shapes left out fit the art to
## the outline's width instead.
@export var piece_art_rect: Dictionary = {&"pickaxe_head": Rect2(1.0, 1.135, 12.0, 5.729)}
## The match at which the piece art starts to show, and the match at which it is fully shown.
@export var piece_art_match_from: float = 0.6
@export var piece_art_match_full: float = 0.92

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

@export_group("Overworking (soft time limit)")
## The piece counts as overworked once the step has run this many times its par time
## (never sooner than overwork_min_seconds). A flashing warning shows from then on.
@export var overwork_after_par_multiple: float = 1.5
## Overworking never starts sooner than this many seconds into the step.
@export var overwork_min_seconds: float = 30.0
## Seconds between the warning and the strain starting to creep up.
@export var overwork_grace_seconds: float = 10.0
## Once overworked and past the grace, strain creeps up by this share per second, in the fire or
## out of it, and no longer falls back below what has crept up.
@export var overwork_strain_per_second: float = 0.02
## Strain added by any blow that is not a clean one (let go outside the sweet spot).
@export var imperfect_hit_strain: float = 0.05

@export_group("Light tools on hot work")
## Seconds of contact one blow counts for a tool that is not safe on hot work (Trufula).
@export var hot_contact_seconds_per_blow: float = 0.25
## Sway (in cells) a scorched light tool has gained by the time it ignites.
@export var scorch_sway_cells: float = 0.0

@export_group("Tool rack")
## On the bench and in practice, offer all three weights of hammer and chisel at the kit's grade,
## so the light and heavy tools can be tried before Rascal owns them.
@export var practice_offers_all_weights: bool = true

@export_group("Scripted players")
## Typical player: how far the aim lands from where they meant, in cells (one standard deviation).
@export var typical_aim_error_cells: float = 0.08
## Typical player: how far from the sweet spot's centre they let go (share of the charge bar,
## one standard deviation).
@export var typical_charge_error: float = 0.07
## Typical player: how far from a cell's centre they aim to push it (in cells).
@export var typical_aim_lean_cells: float = 0.33
## Typical player: seconds of thought before each blow, before they start to charge.
@export var typical_think_seconds: float = 0.5
## Typical player: after this many par times they press Done if the piece would pass.
@export var typical_give_up_par_multiple: float = 2.5
## Typical player: how late (seconds) they react to the sway when steering against it. The
## sway moves at one speed, so the error this leaves is the same size for every grade.
@export var typical_sway_lag_seconds: float = 0.3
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


func charge_seconds(weight_class: StringName) -> float:
	match weight_class:
		&"light": return charge_seconds_light
		&"heavy": return charge_seconds_heavy
	return charge_seconds_standard


func sway_cells_for_grade(grade: int) -> float:
	match grade:
		CraftGrade.C: return sway_cells_c
		CraftGrade.B: return sway_cells_b
		CraftGrade.A: return sway_cells_a
	return 0.0
