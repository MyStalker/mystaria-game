class_name SinteringMinigame
extends SmeltingMinigame
## Sintering (smithing expansion section 7): the pressed tungsten compacts are heated in the
## furnace just below melting until the powder fuses, then drawn out with the tongs.
##
## This is the smelting minigame with a different goal, by design: the spec asks to reuse the
## existing heating mechanics rather than build a second furnace. Everything about the fire is
## smelting's (bellows on Space, coal on the shovel, ash, the brush, the lopsided-fire meter), and
## SmeltingBots play it unchanged. The draught is off (SinteringConfig.draught: "no drift for now",
## Stalker, December 16). What changes:
##
##   band     the sintering band and ideal from sintering.tres (lower than smelting, below the
##            melting point), not the material's smelt band
##   soak     the soak bar (smelting's melt bar) fills over soak_seconds_per_compact x compacts
##   slump    too long above the band slumps the compacts (smelting's "burned"), an F
##   finish   the compacts are drawn out with the tongs when the soak bar is full
##
## Speed = par / time to fill the soak bar. Precision = share of the soak spent near the ideal
## heat, minus penalties for time above the band and time with a lopsided fire (smelting's rule).
## The furnace is never put down part-way (hot work), as in smelting.

const SINTER_CUE_DIR := "res://features/crafting/minigames/sintering/cues/"

var scfg: SinteringConfig
## Compacts in the furnace (from the step's inputs).
var compacts: int = 2


func _start() -> void:
	# Sintering steps hold the compacts in tongs; the coal shovel is the furnace's own. If the
	# recipe step does not list a shovel, use the furnace's built-in one (a neutral implement).
	if context.rules != null and not context.implements.has(&"shovel"):
		context.implements[&"shovel"] = CraftImplements.stand_in(context.rules, &"shovel")
	super._start()
	scfg = cfg as SinteringConfig
	if scfg == null:
		push_warning("Sintering: context.config is not a SinteringConfig; using defaults")
		scfg = SinteringConfig.new()
	CraftAudio.register_cues(SINTER_CUE_DIR)
	# No drift for now (Stalker, December 16): the draught never pushes the heat, and its needle
	# hides (the view draws it only while draught_amplitude > 0).
	if not scfg.draught:
		draught_amplitude = 0.0
	# The sintering band, with the forge tier's room for error as in smelting.
	ideal = scfg.sinter_ideal
	var tol := context.tolerance()
	band_min = ideal - (ideal - scfg.sinter_band_min) * tol
	band_max = ideal + (scfg.sinter_band_max - ideal) * tol
	var station_precision := (context.precision(&"furnace") + context.precision(&"bellows")) * 0.5
	ideal_half = minf(cfg.ideal_half_width * station_precision * tol, (band_max - band_min) * 0.5)
	compacts = scfg.default_compacts
	if context.step != null and context.step.inputs.has(scfg.compact_item):
		compacts = int(context.step.inputs[scfg.compact_item])
	melt_seconds = scfg.soak_seconds_per_compact * maxi(compacts, 1)


func _guide_lines() -> Array[String]:
	return [
		"Sintering fuses the pressed powder without melting it: hold the furnace in the band until the soak bar is full.",
		"Space (or click the bellows): pump. Each pump adds heat; heat leaks away all the time.",
		"Sintering band %d to %d degrees, ideal %d (the gold zone, %d either side with this furnace)." % [roundi(band_min), roundi(band_max), roundi(ideal), roundi(ideal_half)],
		"The soak bar only fills inside the band, fastest in the gold zone. %d compacts: %d s of gold-zone soaking." % [compacts, roundi(melt_seconds)],
		"Above %d degrees the slump meter fills. %d seconds in total slumps the compacts." % [roundi(band_max), roundi(cfg.burn_seconds_to_fail)],
		"The fire works as in smelting: hold left click on the coal pile to fill the shovel, carry it calmly over the fire bed and left click to tip it out (a jerk spills coal; the mouse wheel tilts the blade a little), keep the coal even, hold right click to brush the ash away, and break big lumps with the coal hammer: hold Shift (shovel empty; the line under the furnace always shows it), hold left click to wind it up and let go: it comes straight down where you aim. Each lump has durability and breaks only when it runs out; weak taps only chip.",
		"When the soak bar is full the compacts are drawn out with the tongs.",
	]


func _finish_melt() -> void:
	add_note("Compacts sintered: %d" % compacts)
	# Drawing the compacts out with the tongs.
	wear_action(&"tongs")
	play_sound(&"sinter_done")
	super._finish_melt()


func _end_badly(reason: StringName, text: String) -> void:
	match reason:
		&"burned":
			reason = &"slumped"
			text = "The compacts slumped: too long above %d degrees." % roundi(band_max)
			play_sound(&"sinter_slump")
		&"cracked":
			text = "The compacts cracked: the fire was piled on one side."
		&"fire_out":
			text = "The fire went out before the compacts had sintered."
	super._end_badly(reason, text)


func _build_view() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_view = SinteringView.new()
	_view.game = self
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
