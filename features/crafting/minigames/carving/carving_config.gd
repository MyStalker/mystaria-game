class_name CarvingConfig
extends Resource
## Every number in the fireless carving minigame (SMITHING_EXPANSION.md, spec section 8).
## Edit res://data/config/crafting/carving.tres. Distances are in cells of the blank (the blank is
## `blank_cells_long` x `blank_cells_high` cells); speeds are per minigame second.
##
## Tool speed on the workpiece (Boughsteel on Trufula 0.5) and tool wear on it (4x) come from
## materials.tres, not from here: this file sets the base rates they multiply.

@export_group("Blank and shapes")
## Cells along the blank (its length in the clamp).
@export var blank_cells_long: int = 120
## Cells across the blank.
@export var blank_cells_high: int = 30
## Target silhouettes by the step's "shape" param. Each point is Vector2(share of the blank's
## length, share of its half height): the half thickness of the finished piece at that point,
## mirrored about the centre line. Points run left to right.
@export var shapes: Dictionary[StringName, PackedVector2Array] = {
	&"haft": PackedVector2Array([Vector2(0.05, 0.62), Vector2(0.10, 0.70), Vector2(0.16, 0.58),
		Vector2(0.24, 0.46), Vector2(0.62, 0.42), Vector2(0.86, 0.52), Vector2(0.95, 0.56)]),
}
## The same shapes seen from above (R3): the piece has two working faces, side and top, and the
## finished piece is what both carvings leave (like real whittling from two profiles). Same point
## format as `shapes`; a shape missing here uses its side profile for the top as well. Keep the
## first and last points at the same length shares as the side profile, so both faces end
## together (an end sawn off on one face is gone from the other too).
## Guess (R3): the haft's top profile is a little slimmer than its side, as a real haft is oval.
@export var top_shapes: Dictionary[StringName, PackedVector2Array] = {
	&"haft": PackedVector2Array([Vector2(0.05, 0.48), Vector2(0.10, 0.54), Vector2(0.16, 0.46),
		Vector2(0.24, 0.38), Vector2(0.62, 0.36), Vector2(0.86, 0.44), Vector2(0.95, 0.46)]),
}
## Names shown for each shape.
@export var shape_names: Dictionary[StringName, String] = {&"haft": "Trufula haft"}
## Shape used when the step names none (or one not listed).
@export var default_shape: StringName = &"haft"
## A piece of the target this share of its cells or bigger cut loose means the work is severed (F).
@export_range(0.0, 0.5) var sever_min_share: float = 0.05

@export_group("The log (R3)")
## The blank is a Trufula log, not a block: wood outside its outline does not exist. Radius of
## the log at its thick end, as a share of the blank's half height.
@export_range(0.5, 1.0) var log_radius_share: float = 0.9
## How much thinner the far end is (share of the radius): logs taper.
@export_range(0.0, 0.3) var log_taper: float = 0.08
## Irregularity of the outline (cells): bumps and dips along the bark.
@export var log_wobble_cells: float = 1.0
## How far in from the blank's ends the sawn ends of the log sit (cells), and how much they wander.
@export var log_end_inset_cells: float = 1.5
@export var log_end_wobble_cells: float = 0.8
## Radius of the rounded edges where the bark meets the sawn ends (cells).
@export var log_corner_cells: float = 6.0
## The log always keeps at least this much wood outside the target shape (cells).
@export var log_min_margin_cells: float = 1.0
## Thickness of the bark drawn on the outer cells, and of the end grain drawn at the sawn ends.
@export var bark_cells: float = 2.2
@export var end_grain_cells: float = 2.5

@export_group("Turning the work and focus (R3)")
## Shift held: the waste goes see-through so the target's blocks read clearly. Working stamina
## it costs per minigame second (then real mana once the pool is empty, like any action).
@export var focus_stamina_per_second: float = 2.0
## How much of the waste still shows while focusing (alpha 0 to 1).
@export_range(0.0, 1.0) var focus_waste_alpha: float = 0.2
## The finished-piece review: degrees per real second the piece turns while Q or E is held
## (visual only; the step's clock is stopped while you look it over). R4: it no longer turns by
## itself or with the mouse (Stalker: only Q and E turn things).
@export var review_spin_degrees_per_second: float = 90.0
## The review draws a waste cell as wood hanging off only when this much of it is left; thinner
## filed remnants read as clean (they are within the waste tolerance anyway).
@export_range(0.5, 1.0) var review_waste_min: float = 0.75
## Final art per shape (Morrie): shown beside the turning piece as "how it should look". Until a
## shape has art, the target shape itself is drawn turning there, so a perfect carve matches it.
## Hook: put the finished asset here (for example &"haft": the haft's icon or render).
@export var finished_art: Dictionary[StringName, Texture2D] = {}

@export_group("Tool bar (R4)")
## Icons for the tool bar buttons, by tool role (&"carving_saw", &"carving_chisel", &"file").
## Hook for Morrie's bespoke icons: until a role has one, a simple shape is drawn in code.
@export var tool_icons: Dictionary[StringName, Texture2D] = {}
## Short names shown on the tool bar buttons, by tool role.
@export var tool_labels: Dictionary[StringName, String] = {
	&"carving_saw": "Saw", &"carving_chisel": "Chisel", &"file": "File",
}

@export_group("Holding the tools")
## R4 (Stalker): only Q and E turn things. Moving the mouse moves the tool and never turns it;
## the mouse wheel does nothing. Degrees one Q / E press turns the tool in hand.
@export var rotate_step_degrees: float = 4.0
## Holding Q or E keeps turning the tool: after this many minigame seconds held...
@export var rotate_hold_delay_seconds: float = 0.18
## ...it turns this many degrees per minigame second until let go.
@export var rotate_hold_degrees_per_second: float = 90.0
## The fastest stroke that counts, for saw and file (cells per second). Faster jiggling does
## nothing more: the wood can only be cut so fast.
## Visible sway of the tool in hand while it is placed, in cells, with the crudest tool (scaled by
## the tool's sway: 0 with the best). Counter it by timing the grab or steering against it.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var tool_sway_cells_worst: float = 0.0
## Seconds for one figure eight of the sway.
@export var tool_sway_cycle_seconds: float = 2.4
@export var stroke_speed_max: float = 90.0

@export_group("Saw (carving knife-saw)")
## Half width of the kerf (cells) with the best and the worst saw. A cruder saw cuts a wider kerf,
## so it needs more room from the line.
@export var saw_kerf_half_width_best: float = 0.75
@export var saw_kerf_half_width_worst: float = 1.05
## Cells the kerf runs forward per cell of stroke, with the best and the worst saw (times the
## tool's speed on this material).
@export var saw_bite_best: float = 0.42
@export var saw_bite_worst: float = 0.28
## Length of the drawn blade (cells).
@export var saw_blade_cells: float = 16.0
## Wear units per cell of material the saw cuts out (times the material's wear table).
@export var saw_wear_per_cell: float = 0.035
## Cells of stroke that cost one "saw_stroke" of working stamina (stamina.tres).
@export var saw_stroke_cells: float = 24.0

@export_group("Chisel (struck with the hammer)")
## Length of a full chip (cells) with the best and the worst chisel (times the tool's speed on
## this material). Lighter blows take a shorter chip.
@export var chip_length_best: float = 12.0
@export var chip_length_worst: float = 9.0
## Half width of a chip at its widest (cells).
@export var chip_half_width: float = 2.5
## Hammer charge (the assembly swing, CraftHammerCharge): seconds to a full charge with the best
## and the worst hammer.
@export var charge_fill_seconds_best: float = 0.7
@export var charge_fill_seconds_worst: float = 0.55
## Centre of the sweet spot and its half width with the best and the worst hammer.
@export var sweet_centre: float = 0.72
@export var sweet_half_width_best: float = 0.1
@export var sweet_half_width_worst: float = 0.07
## How far an overcharged blow can knock the chisel off its mark (cells) and how often it jumps.
@export var shake_max_cells: float = 2.5
@export var shake_interval: float = 0.04
## Seconds after a blow before the hammer can be raised again.
@export var chisel_recover_seconds: float = 0.25
## Wear units per cell of material a chip takes out.
@export var chisel_wear_per_cell: float = 0.03

@export_group("File")
## Length and thickness of the file's face (cells).
@export var file_length_cells: float = 10.0
@export var file_thickness_cells: float = 3.0
## Material each exposed cell under the face loses per cell of stroke, with the best and the
## worst file (times the tool's speed on this material).
@export var file_bite_best: float = 0.065
@export var file_bite_worst: float = 0.042
## Wear units per unit of material filed away.
@export var file_wear_per_cell: float = 0.035
## Cells of stroke that cost one "file_stroke" of working stamina.
@export var file_stroke_cells: float = 20.0

@export_group("Scoring")
## Precision: how close the piece is to the shape, measured all round its outline in cells deep.
## Material left on beyond the outline: free up to the tolerance, precision 0 at `for_zero`.
@export var excess_tolerance_depth: float = 0.12
@export var excess_depth_for_zero: float = 2.0
## Material cut away inside the outline (never comes back): free up to the tolerance, precision
## 0 at `for_zero`. Overcutting is the costlier mistake.
@export var overcut_tolerance_depth: float = 0.04
@export var overcut_depth_for_zero: float = 0.9
## Finishing with the piece cut away deeper than this on average is an F.
@export var overcut_fail_depth: float = 1.2
## Score split for this step.
@export var speed_weight: float = 0.3
@export var precision_weight: float = 0.7

@export_group("Scripted players (tests and tuning)")
## How far from the line the perfect player saws (cells beyond the kerf's half width).
@export var bot_saw_margin_cells: float = 1.1
## Seconds the scripted players take to move a tool to its next place.
@export var bot_move_seconds: float = 0.25
## Typical player: aim error (cells) and angle error (degrees) when placing a tool.
@export var typical_offset_error_cells: float = 0.45
@export var typical_angle_error_degrees: float = 1.5
## Typical player: extra room it leaves when sawing (cells) and pause between moves (seconds).
@export var typical_extra_margin_cells: float = 1.6
@export var typical_think_seconds: float = 0.7
## Typical player: share of the strokes a careful file pass needs that it gives up after.
@export var typical_file_give_up: float = 0.85
## Typical player: how far off the line it keeps its chisel chips (cells).
@export var typical_chip_gap_cells: float = 0.6
## Typical player: chips are struck this share of a chip's length apart along the outline.
@export var typical_chip_spacing: float = 0.9
## Typical player: error in its hammer release (seconds).
@export var typical_release_error_seconds: float = 0.06
## Typical player: how late (seconds) it reacts to the tool's sway when placing it, so it is off
## by however far the sway moved in that time.
@export var typical_sway_lag_seconds: float = 0.3


func shape(name: StringName) -> PackedVector2Array:
	return shapes.get(name, shapes.get(default_shape, PackedVector2Array()))


## The top profile for `name`: its own if listed in top_shapes, else the side profile.
func top_shape(name: StringName) -> PackedVector2Array:
	var key := name if shapes.has(name) else default_shape
	return top_shapes.get(key, shape(key))


func shape_name(name: StringName) -> String:
	return shape_names.get(name, String(name).capitalize())
