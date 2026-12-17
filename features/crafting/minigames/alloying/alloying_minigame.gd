class_name AlloyingMinigame
extends CraftMinigame
## Alloying (spec section 6): a short stage before smelting. Measure the ingredients, tip them into
## the mixing bin, stir them until the charge is even, then tip it out as an alloy charge for the
## furnace. Both the proportions and the evenness make up precision.
##
## The bench (Stalker's playtest, Dec 15): three containers, and the shovel (Dec 15 R4: "For
## dragging on alloy, make it instead so it works off a shovel visibly filling up. Use the same
## shovels and controls as for smelt."). The controls are smelting's:
##   Move the mouse                the shovel follows, a little behind (smelting's own shovel,
##                                 AlloyingShovel: same blade, grip, tilt and grade sizes, facing
##                                 left)
##   Hold left click on a supply   scoop that ingredient onto the blade, grain by grain, until it
##                                 is full or you let go; the grains sit on the blade by friction
##   Mouse wheel                   tilt the blade a little (limited either way; it never flips)
##   Left click elsewhere          tip the shovel out: the grains pour off the tip (the dashed
##                                 line) into the cup under it, where its scale weighs them
##   Left click a cup              (shovel empty) tip the whole cup into the mixing bin below it
##   Right click (shovel loaded)   empty the shovel straight back into its supply (Stalker, Dec 17)
##   Right click a cup             (shovel empty) scoop a little back out of it into its supply
##   Hold left click in the bin    (shovel empty) stir with the paddle
##   Space                         tip the charge out and end the step
##   Cups   two measuring cups, each on a scale that weighs it live. A cup holds one ingredient
##          at a time: a tip-out of another ingredient over it is refused, and stray grains of
##          another ingredient bounce off it. Its Dump back button pours it all back.
##   Bin    the mixing crucible. A tip-out from the shovel straight over it is refused: measure it
##          in a cup first. Grains spilled off a clumsily carried shovel over it do fall in,
##          unmeasured (a guess). "Empty the bin" returns its contents to the supply only while
##          it holds one ingredient; once a second one is in (a crumb of coal in the iron) it
##          cannot go back, unless Rascal has learned transmutation, which separates it back into
##          the supplies for mana.
##   Mix    the paddle blends what it passes through. A heavy charge (Adamantite) drags the
##          paddle: half speed, slow to get going.
## Grains spilled anywhere else go back to their supply. Shovel grade only makes play harder (a
## smaller shovel, more trips); it never touches the score.
## The proportion bars show what is in the bin but no longer the target: the small recipe book on
## the bench (click it; Escape or a click closes it) lists each alloy's proportions by Quality
## tier and grade.
##
## Which alloy is mixed comes from the step's `alloy` param, its ingredients and proportions from
## alloying.tres. All numbers: AlloyingConfig. Rules every minigame keeps:
## features/crafting/MINIGAME_INTERFACE.md.

const PANEL_WIDTH := 330.0
const SUPPLY_WIDTH := 150.0
const BLANK := "—"
## The painted Dump back tag's size on screen, against its 239 x 165 painting.
const DUMP_TAG_SCALE := 0.46
const ROMAN: PackedStringArray = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

var cfg: AlloyingConfig
var mix: AlloyingMixDef
var bed: AlloyingBed
var handling: CraftHandling

## Target share of each ingredient (scored against; no longer drawn on the bars).
var targets := PackedFloat32Array()
## Share either side of each target that counts as exact (furnace precision).
var ratio_tolerance: float = 0.03
## Evenness that counts as fully mixed (furnace precision).
var evenness_full: float = 0.95
## Evenness right now (updated every step).
var evenness_now: float = 1.0
## Stalker (Dec 15): keep the ratio bars, but the target is no longer shown on them.
var show_ratio_target: bool = false

## The measuring cups: which ingredient each holds (-1 empty) and how many cells.
var cup_kind := PackedInt32Array()
var cup_cells := PackedInt32Array()

## The shovel (smelting's, on alloying's bench): blade, tilt and the grains on it (physics).
var shovel: AlloyingShovel
## How big the blade is against the best one (1.0): shovel power ^ shovel_size_exponent, as in
## smelting.
var shovel_size: float = 1.0
## Cells one shovelful carries (shovel_capacity_cells x shovel power).
var shovel_capacity: float = 200.0
## True while left click is held in a supply (grains come onto the blade while it is in one).
var scooping: bool = false
## Grains that fell off the shovel before it was tipped: on the floor or off a cup (back to their
## supply), and into the mixing bin unmeasured.
var spilled_grains: int = 0
var spilled_into_bin: int = 0
## Shovelfuls tipped out.
var shovelfuls: int = 0
var _scoop_kind: int = -1
var _scoop_acc: float = 0.0
var _phys_accum: float = 0.0
var _load_cells_unpaid: float = 0.0
## Cup being tipped into the bin, or -1, and the column its grains fall at.
var tipping: int = -1
var tip_column: float = 0.0
var _tip_acc: float = 0.0
## Cells of each ingredient tipped into the bin (since it was last emptied).
var poured := PackedInt32Array()

## Where the player's hand is, in crucible units (column, row; y up).
var hand := Vector2.ZERO
## The paddle: where it is, how fast it moves, and whether it is down in the charge.
var paddle := Vector2.ZERO
var paddle_vel := Vector2.ZERO
var stirring: bool = false
## The paddle's recent path through the charge, one point per cell travelled (newest last).
var wake: Array[Vector2] = []
## Cells of paddle travel through the charge, in total.
var stir_distance: float = 0.0
var _stir_unpaid: float = 0.0
var _level_owed: float = 0.0
## Seconds a warning stays up before the next hint replaces it.
var _message_hold: float = 0.0
var _sound_cooldown: float = 0.0

var message: String = ""

## The recipe book: open or shut, and which spread (two alloys a spread) is showing.
var book_open: bool = false
var book_spread: int = 0

## Which paw pose the paddle is drawn in (the drawing's own state; see _draw_paddle).
var _paw_stirring: bool = false

## Last mouse position (screen).
var _mouse := Vector2.ZERO

var _tip_button: Button
var _down_button: Button
var _empty_button: Button
var _dump_buttons: Array[Button] = []


func _start() -> void:
	cfg = context.config as AlloyingConfig
	CraftAudio.register_cues("res://features/crafting/minigames/alloying/cues/")
	mix = _find_mix()
	targets = mix.target_shares()
	var furnace := context.implement(context.step.station if context.step.station != &"" else &"furnace")
	ratio_tolerance = furnace.by_precision(cfg.ratio_tolerance_best, cfg.ratio_tolerance_worst)
	evenness_full = furnace.by_precision(cfg.evenness_full_best, cfg.evenness_full_worst)
	handling = context.handling()
	bed = AlloyingBed.new(cfg.bed_columns, cfg.bed_rows, mix.kinds(), cfg.repose_step, context.rng_seed)
	poured.resize(mix.kinds())
	cup_kind.resize(maxi(cfg.cup_count, 1))
	cup_kind.fill(-1)
	cup_cells.resize(cup_kind.size())
	hand = Vector2(cfg.bed_columns * 0.5, cfg.fill_rows * 0.5)
	paddle = hand
	_build_shovel()
	set_score_weights(cfg.speed_weight, cfg.precision_weight)
	message = _hint()
	_build_buttons()


func _tick(dt: float) -> void:
	_sound_cooldown = maxf(_sound_cooldown - dt, 0.0)
	_step_scoop(dt)
	_step_shovel(dt)
	_step_tip(dt)
	bed.step(dt, cfg.fall_seconds)
	_step_paddle(dt)
	evenness_now = bed.evenness()
	_message_hold = maxf(_message_hold - dt, 0.0)
	if _message_hold <= 0.0:
		message = _hint()
	_refresh_buttons()
	queue_redraw()


## What to do next, for the line at the top. Never says whether the proportions are right: the
## player measures them against the recipe book.
func _hint() -> String:
	if stirring:
		if mix_quality() >= 1.0:
			return "Fully mixed. Press Space to tip the charge out."
		return "Keep stirring through the whole charge until the evenness bar reaches its marker."
	if tipping >= 0:
		return "Tipping cup %d into the mixing bin." % (tipping + 1)
	if scooping and shovel.supply_under() >= 0:
		return "Scooping %s onto the shovel: %s on it. Let go when it holds what you need." % [mix.label(shovel.supply_under()).to_lower(), grams_text(shovel_cells())]
	if shovel.tipping():
		return "Tipping the shovel out."
	if not shovel.is_empty():
		return "Carry the shovel calmly over a cup and left click to tip it in (%s of %s on it)." % [grams_text(shovel_cells()), mix.label(shovel.load_kind()).to_lower()]
	var loaded := bed.filled() + bed.falling.size()
	if loaded < cfg.fill_cells() * cfg.min_fill_share:
		for c in cup_kind.size():
			if cup_cells[c] > 0:
				return "Left click cup %d to tip it into the mixing bin, or right click it to scoop a little back." % (c + 1)
		return "Hold left click in a supply to fill the shovel, then tip it into a cup to weigh it. The recipe book has the proportions."
	if mix_quality() < 1.0:
		return "Loaded. Now hold left click in the mixing bin and move the mouse to stir."
	return "Fully mixed. Press Space to tip the charge out."


## Shows a warning for a few seconds instead of the usual hint.
func _warn(text: String) -> void:
	message = text
	_message_hold = cfg.warning_seconds


func _guide_lines() -> Array[String]:
	var lines: Array[String] = []
	lines.append("%s: the recipe book on the bench (bottom left) lists its proportions. Each share counts as exact within %.1f points." % [mix.display_name, ratio_tolerance * 100.0])
	lines.append("The shovel works as at the furnace: it follows the mouse a little behind. Hold left click with it in a supply to fill it (%s with this shovel; let go sooner for less), carry it calmly over a measuring cup and left click to tip it in; the grains pour off the tip (the dashed line). The scale under the cup weighs them. A cup holds one ingredient at a time." % grams_text(shovel_capacity))
	lines.append("Carry it calmly: a jerk, a hard stop or tilting it too far throws grains off. They go back to their supply, unless they fall into the mixing bin. The mouse wheel tilts the blade a little. A better shovel is bigger and carries more.")
	lines.append("Right click with grains on the shovel to empty it straight back into its supply.")
	lines.append("Right click a cup to scoop a little back out. Its Dump back button pours it all back into the supply.")
	lines.append("With the shovel empty, left click a cup to tip it into the mixing bin. The bin only goes back to the supply while it holds one ingredient%s." % (" (or transmute it apart, for mana)" if context.transmutation_known else ""))
	lines.append("With the shovel empty, hold left click in the bin and move to stir. Fully mixed at %d%% evenness." % roundi(evenness_full * 100.0))
	lines.append("Space tips the charge out. Put it down keeps it for later.")
	var heavy := handling.describe()
	if heavy != "":
		lines.append(heavy + " The paddle drags and keeps going when you change direction.")
	return lines


func _supports_suspend() -> bool:
	return true


func _save_state() -> Dictionary:
	return {"bed": bed.save_state(), "poured": Array(poured), "stir_distance": stir_distance,
		"cup_kind": Array(cup_kind), "cup_cells": Array(cup_cells)}


func _restore_state(state: Dictionary) -> void:
	bed.restore_state(state.get("bed", {}))
	var p: Array = state.get("poured", [])
	for k in mini(p.size(), poured.size()):
		poured[k] = int(p[k])
	var ck: Array = state.get("cup_kind", [])
	var cc: Array = state.get("cup_cells", [])
	for c in mini(mini(ck.size(), cc.size()), cup_kind.size()):
		cup_kind[c] = int(ck[c])
		cup_cells[c] = int(cc[c])
	stir_distance = float(state.get("stir_distance", 0.0))
	evenness_now = bed.evenness()
	_warn("Back to the bench. The cups and the bin are as you left them.")


# --- Actions (scripted players call these too) ------------------------------------------------------

## Moves the shovel: where the player holds it (the mouse), in bench units. The blade follows
## with a little lag (smelting's shovel). Held still while stirring.
func move_shovel(at: Vector2) -> void:
	if shovel == null or stirring:
		return
	shovel.move_to(at)


## Tilts the held blade by `steps` mouse wheel notches (positive tips it down), within its limits.
func tilt_shovel(steps: float) -> void:
	if not accepting_input():
		return
	shovel.turn(steps)


## Starts scooping (left button held in a supply). While it is held and the blade is in a supply,
## grains of that ingredient come onto the blade in _tick() and settle there, until the shovel holds
## what it can carry or the button is let go (stop_scooping()). `kind` -1: whichever supply the
## blade is in. False, with a message, if the shovel is full or holds another ingredient.
func start_scooping(kind: int = -1) -> bool:
	if not accepting_input() or shovel.tipping():
		return false
	if kind < 0:
		kind = shovel.supply_under()
	if kind < 0 or kind >= mix.kinds():
		return false
	var held := shovel.load_kind()
	if held >= 0 and held != kind:
		_warn("The shovel holds %s: tip it into a cup (or back into its supply) first." % mix.label(held).to_lower())
		return false
	if shovel_cells() >= shovel_capacity - cfg.cells_per_grain * 0.5:
		_warn("The shovel is full. Carry it over a cup and left click to tip it in.")
		return false
	stop_tip()
	stirring = false
	scooping = true
	_scoop_kind = kind
	return true


func stop_scooping() -> void:
	scooping = false


## Cells of powder on the shovel.
func shovel_cells() -> float:
	return shovel.load_cells() if shovel else 0.0


## The line drawn under the blade while it holds powder: what is on it, out of what it can carry.
func shovel_label() -> String:
	return "%s / %s on the shovel" % [grams_text(shovel_cells()), grams_text(shovel_capacity)]


## Tips the shovel out (left click away from the supplies and, with it empty, the cups and the
## bin): the blade turns past its limit, the grains slide off the tip and fall, then the blade comes
## back. Refused (false, with a message) when the shovel is empty or already tipping, when it would
## pour straight into the mixing bin (measure it in a cup first), and over a cup that holds another
## ingredient or is full.
func tip() -> bool:
	if not accepting_input() or shovel.tipping():
		return false
	if shovel.is_empty():
		_warn("The shovel is empty: hold left click with it in a supply first.")
		return false
	var at := shovel.pour_target()
	var kind := shovel.load_kind()
	match at.where:
		&"bin":
			_warn("Measure it in a cup first, then tip the cup into the mixing bin.")
			return false
		&"cup":
			var c: int = at.index
			if cup_cells[c] > 0 and cup_kind[c] >= 0 and cup_kind[c] != kind:
				_warn("Cup %d holds %s. A measuring cup takes one ingredient: tip it into the bin or dump it back first." % [c + 1, mix.label(cup_kind[c]).to_lower()])
				return false
			if cup_cells[c] >= cfg.cup_capacity_cells():
				_warn("Cup %d is full." % (c + 1))
				return false
	scooping = false
	shovel.start_tip()
	shovelfuls += 1
	play_sound(&"alloy_pour")
	return true


## Left click on a cup with the shovel empty: tips the whole cup into the mixing bin under it.
func tip_cup(cup: int) -> bool:
	return start_tip(cup)


## Starts tipping cup `cup` into the mixing bin, its grains falling at `column` (-1: under the
## cup's place on the bench). False, with a message, if the cup is empty.
func start_tip(cup: int, column: float = -1.0) -> bool:
	if not accepting_input() or cup < 0 or cup >= cup_kind.size():
		return false
	if cup_cells[cup] <= 0:
		_warn("Cup %d is empty. Tip a shovelful into it from a supply first." % (cup + 1))
		return false
	stop_scooping()
	stirring = false
	if tipping != cup:
		_tip_acc = 0.0
	tipping = cup
	set_tip_column(cup_column(cup) if column < 0.0 else column)
	return true


func set_tip_column(column: float) -> void:
	tip_column = clampf(column, 0.0, cfg.bed_columns - 0.001)


func stop_tip() -> void:
	tipping = -1


## Right click with grains on the shovel: they all go back to their supply. Returns cells.
func empty_shovel_back() -> int:
	if not accepting_input() or shovel.is_empty() or shovel.tipping():
		return 0
	var kind := shovel.load_kind()
	stop_scooping()
	var n := roundi(shovel.empty_back())
	if n > 0:
		_warn("Emptied %s of %s back into its supply." % [grams_text(n), mix.label(kind).to_lower()])
		play_sound(&"alloy_pour")
	return n


## Right click on a cup: scoops a little (scoop_cells) back out into its supply. Returns cells.
func scoop_back(cup: int) -> int:
	if not accepting_input() or cup < 0 or cup >= cup_kind.size() or cup_cells[cup] <= 0:
		return 0
	var n := mini(cfg.scoop_cells, cup_cells[cup])
	cup_cells[cup] -= n
	if cup_cells[cup] <= 0:
		_empty_cup(cup)
	play_sound(&"alloy_pour")
	return n


## Pours the whole cup back into its supply. Returns cells.
func dump_cup(cup: int) -> int:
	if not accepting_input() or cup < 0 or cup >= cup_kind.size() or cup_cells[cup] <= 0:
		return 0
	var n := cup_cells[cup]
	var kind := cup_kind[cup]
	_empty_cup(cup)
	_warn("Dumped %s of %s back into its supply." % [grams_text(n), mix.label(kind).to_lower()])
	play_sound(&"alloy_pour")
	return n


## Whether the mixing bin can go back to the supplies now:
## {"ok", "transmute" (separating a mix by transmutation), "mana", "reason"}.
func bin_return_option() -> Dictionary:
	var out := {"ok": false, "transmute": false, "mana": 0.0, "reason": ""}
	var present := bed.kinds_present()
	if present.is_empty():
		out.reason = "The mixing bin is empty."
		return out
	if present.size() == 1:
		out.ok = true
		return out
	var names := PackedStringArray()
	for k in present:
		names.append(mix.label(k).to_lower())
	if not context.transmutation_known:
		out.reason = "The bin holds %s mixed together. Mixed powder cannot go back into the supplies." % " and ".join(names)
		return out
	out.transmute = true
	out.mana = transmute_back_mana()
	if not context.practice and context.stamina != null and context.stamina.vitals != null \
			and out.mana > context.stamina.vitals.mana() + 0.0001:
		out.reason = "Not enough mana to transmute it apart (needs %d)." % ceili(out.mana)
		return out
	out.ok = true
	return out


## Empties the mixing bin back into the supplies. Only while it holds one ingredient, or, with
## transmutation learned, by separating the mix for mana. False (with a message) if refused.
func return_bin() -> bool:
	if not accepting_input():
		return false
	var option := bin_return_option()
	if not option.ok:
		_warn(option.reason)
		return false
	if option.transmute:
		_pay_mana(option.mana)
	stop_tip()
	stop_stir()
	var back := bed.clear()
	poured.fill(0)
	stir_distance = 0.0
	evenness_now = bed.evenness()
	var total := 0
	for v in back:
		total += v
	if option.transmute:
		_warn("Transmuted the mix apart: %s back into the supplies." % grams_text(total))
		play_sound(&"craft_transmute")
	else:
		_warn("Returned %s back into the supply." % grams_text(total))
		play_sound(&"alloy_pour")
	return true


## Mana the "Transmute it back apart" costs: the step's own transmutation cost (its work units x
## transmute_mana_per_work_unit in transmutation.tres; 3 mana for an alloy step). A guess:
## separating the bin costs what transmuting the whole step would.
func transmute_back_mana() -> float:
	var units := context.step.work_units if context.step.work_units >= 0.0 else context.rules.stamina.work_units(context.operation)
	return units * context.rules.transmutation.transmute_mana_per_work_unit


## Moves the hand (the mouse) to `at`, in crucible units.
func set_hand(at: Vector2) -> void:
	hand = Vector2(clampf(at.x, 0.0, cfg.bed_columns), clampf(at.y, 0.0, cfg.bed_rows))
	if not stirring:
		paddle = hand


## Puts the paddle down into the charge at the hand.
func start_stir() -> void:
	if not accepting_input():
		return
	stop_scooping()
	stop_tip()
	stirring = true
	paddle = hand
	paddle_vel = Vector2.ZERO
	wake.clear()


func stop_stir() -> void:
	stirring = false
	wake.clear()
	paddle_vel = Vector2.ZERO


## Tips the charge out and ends the step. False (with a message) if there is too little in.
func finish() -> bool:
	if not accepting_input():
		return false
	bed.land_all()
	stop_scooping()
	stop_tip()
	stop_stir()
	if bed.filled() < cfg.fill_cells() * cfg.min_fill_share:
		_warn("Not enough in the mixing bin yet: fill it to the line first.")
		return false
	var err := ratio_error()
	var even := bed.evenness()
	add_note("Proportions: %s (target %s)." % [_shares_text(bed.settled_shares()), _shares_text(targets)])
	add_note("Mixing: %d%% even (fully mixed at %d%%)." % [roundi(even * 100.0), roundi(evenness_full * 100.0)])
	if spilled_grains > 0:
		add_note("Grains spilled off the shovel back to their supply: %d" % spilled_grains)
	if spilled_into_bin > 0:
		add_note("Grains spilled off the shovel into the mixing bin, unmeasured: %d" % spilled_into_bin)
	var heavy := handling.describe()
	if heavy != "":
		add_note(heavy)
	if err >= cfg.fail_ratio_error:
		play_sound(&"alloy_spoil")
		fail(&"wrong_ratio", "The proportions were so far off that the charge would not take.")
		return true
	if even < cfg.fail_evenness:
		play_sound(&"alloy_spoil")
		fail(&"unmixed", "The charge went into the furnace in streaks, barely mixed.")
		return true
	play_sound(&"alloy_tip")
	complete(precision_now())
	return true


## Puts the unfinished charge down (an unfinished workpiece); nothing mixed so far is lost.
func put_down() -> void:
	if not accepting_input():
		return
	stop_scooping()
	stop_tip()
	stop_stir()
	# Grains still on the shovel go back to their supply (a guess: only the cups and the bin are
	# kept with the unfinished work).
	shovel.pieces.clear()
	scooping = false
	var fill := clampf(float(bed.filled()) / cfg.fill_cells(), 0.0, 1.0)
	var stage := "Loading" if fill < cfg.min_fill_share else "Mixing"
	suspend(stage, 0.5 * fill + 0.5 * mix_quality(), precision_now())


## Opens the recipe book. The minigame clock keeps running while it is open (a guess: reading
## the book is part of the work; the Guide is the pause).
func open_book() -> void:
	book_open = true
	stop_scooping()
	stop_stir()
	_refresh_buttons()
	queue_redraw()


func close_book() -> void:
	book_open = false
	_refresh_buttons()
	queue_redraw()


func book_spreads() -> int:
	return maxi(int(ceil(cfg.mixes.size() / 2.0)), 1)


func turn_book(pages: int) -> void:
	book_spread = clampi(book_spread + pages, 0, book_spreads() - 1)
	queue_redraw()


# --- Readouts -----------------------------------------------------------------------------------

## The largest gap between an ingredient's settled share and its target.
func ratio_error() -> float:
	var s := bed.settled_shares()
	var worst := 0.0
	for k in mix.kinds():
		worst = maxf(worst, absf(s[k] - targets[k]))
	return worst


## 0 to 1: the proportions part of precision.
func ratio_quality() -> float:
	if bed.filled() == 0:
		return 0.0
	var over := ratio_error() - ratio_tolerance
	if over <= 0.0:
		return 1.0
	return clampf(1.0 - over / maxf(cfg.ratio_zero_error - ratio_tolerance, 0.001), 0.0, 1.0)


## 0 to 1: the evenness part of precision.
func mix_quality() -> float:
	if bed.filled() == 0:
		return 0.0
	return clampf((evenness_now - cfg.evenness_zero) / maxf(evenness_full - cfg.evenness_zero, 0.001), 0.0, 1.0)


func precision_now() -> float:
	var w := clampf(cfg.ratio_share_of_precision, 0.0, 1.0)
	return w * ratio_quality() + (1.0 - w) * mix_quality()


## Cells the target asks for of ingredient `kind` in a charge up to the fill line.
func target_cells(kind: int) -> int:
	return roundi(cfg.fill_cells() * targets[kind])


## Settled plus falling cells of ingredient `kind` in the mixing bin.
func cells_of(kind: int) -> float:
	return bed.totals()[kind] + bed.in_flight()[kind]


## Cells of ingredient `kind` waiting in the cups.
func cup_cells_of(kind: int) -> int:
	var n := 0
	for c in cup_kind.size():
		if cup_kind[c] == kind:
			n += cup_cells[c]
	return n


## The cup ingredient `kind` goes into by default: the one already holding it, else the first
## empty one, else -1.
func cup_for(kind: int) -> int:
	for c in cup_kind.size():
		if cup_kind[c] == kind and cup_cells[c] > 0:
			return c
	for c in cup_kind.size():
		if cup_cells[c] <= 0:
			return c
	return -1


## What a cup's scale reads, in grams.
func cup_grams(cup: int) -> float:
	return cup_cells[cup] * cfg.grams_per_cell


func grams_text(cells: float) -> String:
	var g := roundi(cells * cfg.grams_per_cell)
	if g >= 1000:
		return "%d,%03d g" % [g / 1000, g % 1000]
	return "%d g" % g


## The text over ingredient `kind`'s proportion bar: what is in the bin, no target.
func ratio_bar_label(kind: int) -> String:
	var settled := bed.settled_shares()
	return "%s  %d%%  (%s)" % [mix.label(kind), roundi(settled[kind] * 100.0), grams_text(bed.totals()[kind])]


## Column over which cup `cup` stands (and tips by default).
func cup_column(cup: int) -> float:
	var n := cup_kind.size()
	var m := clampf(cfg.spout_margin_share, 0.0, 0.5)
	if n <= 1:
		return cfg.bed_columns * 0.5
	return cfg.bed_columns * (m + (1.0 - 2.0 * m) * float(cup) / (n - 1))


## Fastest the paddle can move through this charge, in cells per second.
func paddle_max_speed() -> float:
	return handling.scale_speed(cfg.paddle_max_speed)


## The recipe book's contents: one entry per alloy in alloying.tres,
## {"alloy", "name", "ingredients": [labels], "grades": [CraftGrade], "rows": [{"quality": n,
## "label": "Quality I", "cells": [text per grade], "blank": bool}]}. A tier whose proportions
## the config does not define is blank (BLANK in every cell), never made up. The proportions do
## not change with the grade in the current design, so a defined tier shows the same mix under
## every grade letter; a grade-specific recipe (a secret ingredient for S) would go here.
func book_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in cfg.mixes:
		var labels := PackedStringArray()
		for i in m.kinds():
			labels.append(m.label(i))
		var rows: Array[Dictionary] = []
		for q in range(1, maxi(cfg.book_quality_tiers, 1) + 1):
			var shares := m.shares_of(m.parts_for_quality(q))
			var text := BLANK
			if not shares.is_empty():
				var pcts := PackedStringArray()
				for v in shares:
					pcts.append(str(roundi(v * 100.0)))
				text = " : ".join(pcts)
			var cells: Array[String] = []
			for g in CraftGrade.ITEM_GRADES:
				cells.append(text)
			rows.append({"quality": q, "label": "Quality %s" % (ROMAN[q - 1] if q <= ROMAN.size() else str(q)),
				"cells": cells, "blank": shares.is_empty()})
		out.append({"alloy": m.alloy, "name": m.display_name, "ingredients": labels,
			"grades": CraftGrade.ITEM_GRADES.duplicate(), "rows": rows})
	return out


# --- Simulation ---------------------------------------------------------------------------------

func _find_mix() -> AlloyingMixDef:
	var alloy: StringName = StringName(context.step.params.get("alloy", &""))
	var m := cfg.mix_for(alloy)
	if m == null and context.material != null:
		m = cfg.mix_for(context.material.id)
	if m == null and not cfg.mixes.is_empty():
		push_warning("Alloying: no mix '%s' in alloying.tres, using '%s'" % [alloy, cfg.mixes[0].alloy])
		m = cfg.mixes[0]
	return m


func _empty_cup(cup: int) -> void:
	cup_cells[cup] = 0
	cup_kind[cup] = -1
	if tipping == cup:
		stop_tip()


func _pay_mana(amount: float) -> void:
	if context.practice or amount <= 0.0 or context.stamina == null or context.stamina.vitals == null:
		return
	context.stamina.vitals.spend_mana(amount)
	result.mana_spent += amount


## Builds the shovel: smelting's, sized by the shovel's power as there, on this bench.
func _build_shovel() -> void:
	# The alloy step lists the shovel since Dec 15 R4. A step that does not (an older recipe) uses
	# a neutral stand-in, as sintering does for its furnace shovel.
	if context.rules != null and not context.implements.has(&"shovel"):
		context.implements[&"shovel"] = CraftImplements.stand_in(context.rules, &"shovel")
	var sc := cfg.shovel_settings()
	var power := context.power(&"shovel")
	shovel_capacity = cfg.shovel_capacity_cells * power
	shovel_size = pow(maxf(power, 0.05), sc.shovel_size_exponent)
	shovel = AlloyingShovel.new(sc, context.rng_seed + 13)
	shovel.set_size(shovel_size)
	# A little steadier than at the furnace (Stalker, Dec 17: "make it just slightly easier to move
	# metal pieces around in alloying without spilling").
	shovel.grip = sc.shovel_grip * cfg.shovel_grip_scale
	shovel.wobble = sc.shovel_wobble * cfg.shovel_wobble_scale
	shovel.bin = bin_box()
	shovel.bin_clearance = cfg.bin_clearance
	shovel.scale_overhang = cfg.scale_overhang
	shovel.supplies.clear()
	for k in mix.kinds():
		shovel.supplies.append(supply_box(k))
	shovel.cups.clear()
	for c in cup_kind.size():
		shovel.cups.append(cup_box(c))
	shovel.bounds = bench_bounds()
	shovel.bin_top = bin_surface_y
	var first := supply_box(0)
	shovel.place(Vector2(first.get_center().x, first.position.y - 20.0))


func _step_scoop(dt: float) -> void:
	if not scooping or shovel.tipping():
		return
	var k := shovel.supply_under()
	if k < 0 or k != _scoop_kind:
		return
	# Heavy powder (Adamantite) is slower to scoop: manipulation speed.
	_scoop_acc += handling.scale_speed(cfg.scoop_grains_per_second) * dt
	while _scoop_acc >= 1.0:
		_scoop_acc -= 1.0
		var room := shovel_capacity - shovel_cells()
		if room < cfg.cells_per_grain * 0.5:
			scooping = false
			return
		if _load_cells_unpaid >= cfg.stamina_load_cells:
			if not spend_stamina_for(&"alloy_load"):
				_warn("Too tired to lift the shovel. Wait a moment for your stamina.")
				scooping = false
				return
			_load_cells_unpaid -= cfg.stamina_load_cells
		_load_cells_unpaid += cfg.cells_per_grain
		var g := shovel.scoop_piece(float(cfg.cells_per_grain), cfg.grain_radius)
		g.kind = k
		if _sound_cooldown <= 0.0:
			play_sound(&"alloy_pour")
			_sound_cooldown = 0.25


## The shovel on fixed physics steps (smelting's rate), then whatever fell off it.
func _step_shovel(dt: float) -> void:
	var h := 1.0 / maxf(shovel.cfg.physics_steps_per_second, 1.0)
	_phys_accum += dt
	while _phys_accum >= h:
		_phys_accum -= h
		shovel.step(h)
		_collect_grains()


## Grains that came off the shovel: into a cup (its scale weighs them), into the mixing bin, or back
## to their supply. Grains that did not come off in a tip-out count as spilled.
func _collect_grains() -> void:
	if shovel.landed.is_empty():
		return
	var tipped := shovel.tipping()
	var in_supply := shovel.supply_under() >= 0
	var spilled := 0
	for hit in shovel.landed:
		var g: SmeltingShovel.Piece = hit.piece
		var cells := roundi(g.fuel)
		match hit.where:
			&"cup":
				var c: int = hit.index
				var fits := cup_kind[c] < 0 or cup_cells[c] <= 0 or cup_kind[c] == g.kind
				if fits and cup_cells[c] + cells <= cfg.cup_capacity_cells():
					cup_kind[c] = g.kind
					cup_cells[c] += cells
				else:
					spilled += 1
					_warn("Cup %d cannot take it: it bounced back to its supply." % (c + 1) if not fits else "Cup %d is full: it spilled back to its supply." % (c + 1))
			&"bin":
				var col := (g.pos.x - bin_box().position.x) / cfg.cell_units()
				for i in cells:
					bed.drop(g.kind, col + bed.rng.randf_range(-1.0, 1.0))
				poured[g.kind] += cells
				spilled_into_bin += 1
				_warn("Grains fell off the shovel into the mixing bin, unmeasured: carry it more gently.")
			&"supply":
				if not tipped and not in_supply:
					spilled += 1
			_:
				spilled += 1
	shovel.landed.clear()
	if spilled > 0 and not tipped:
		spilled_grains += spilled
		_warn("Grains fell off the shovel: carry it more gently.")


func _step_tip(dt: float) -> void:
	if tipping < 0:
		return
	_tip_acc += cfg.tip_cells_per_second * dt
	var cup := tipping
	var kind := cup_kind[cup]
	while _tip_acc >= 1.0 and cup_cells[cup] > 0:
		if bed.filled() + bed.falling.size() >= cfg.capacity_cells():
			_warn("The mixing bin is full to the brim.")
			stop_tip()
			return
		_tip_acc -= 1.0
		var spread := cfg.stream_spread_columns
		bed.drop(kind, tip_column + bed.rng.randf_range(-spread, spread))
		poured[kind] += 1
		cup_cells[cup] -= 1
	if cup_cells[cup] <= 0:
		_empty_cup(cup)
	if _sound_cooldown <= 0.0:
		play_sound(&"alloy_pour")
		_sound_cooldown = 0.25


func _step_paddle(dt: float) -> void:
	if not stirring:
		return
	var want := (hand - paddle) / maxf(cfg.paddle_follow_seconds, 0.001)
	want = want.limit_length(paddle_max_speed())
	paddle_vel = handling.steer(paddle_vel, want, cfg.paddle_accel, dt)
	var before := paddle
	paddle += paddle_vel * dt
	paddle = Vector2(clampf(paddle.x, 0.0, cfg.bed_columns), clampf(paddle.y, 0.0, cfg.bed_rows))
	if paddle != before + paddle_vel * dt:
		# Against the crucible wall: the paddle stops there.
		paddle_vel = (paddle - before) / dt
	var travel := paddle.distance_to(before)
	if travel <= 0.0:
		return
	# The wake keeps a point for every cell the paddle has moved, plus where it is now.
	if wake.is_empty() or paddle.distance_to(wake[wake.size() - 1]) >= 1.0:
		wake.append(paddle)
		while wake.size() > maxi(cfg.wake_length, 1):
			wake.remove_at(0)
	var path := wake.duplicate()
	path.append(paddle)
	var touched := bed.stir(path, cfg.paddle_radius, 1.0 - exp(-cfg.mix_per_cell * travel))
	if touched == 0:
		return
	_level_owed += travel * cfg.level_cells_per_cell
	if _level_owed >= 1.0:
		var r := cfg.paddle_radius
		bed.level(int(paddle.x - r), int(paddle.x + r), int(_level_owed))
		_level_owed -= floorf(_level_owed)
	stir_distance += travel
	_stir_unpaid += travel
	if _stir_unpaid >= cfg.stamina_stir_cells:
		_stir_unpaid -= cfg.stamina_stir_cells
		if not spend_stamina_for(&"alloy_stir"):
			_warn("Too tired to stir. Wait a moment for your stamina.")
			stop_stir()
			return
	if _sound_cooldown <= 0.0:
		play_impact(&"alloy_stir")
		_sound_cooldown = 0.3


func _shares_text(s: PackedFloat32Array) -> String:
	var parts := PackedStringArray()
	for k in mix.kinds():
		parts.append("%s %d%%" % [mix.label(k), roundi(s[k] * 100.0)])
	return ", ".join(parts)


# --- Input --------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# Escape closes the book before the pause menu sees it.
	if book_open and is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		close_book()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if book_open:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT and book_spreads() > 1 and _book_arrow_rect(-1).has_point(event.position):
				turn_book(-1)
			elif event.button_index == MOUSE_BUTTON_LEFT and book_spreads() > 1 and _book_arrow_rect(1).has_point(event.position):
				turn_book(1)
			else:
				close_book()
		accept_event()
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		set_hand(screen_to_bed(event.position))
		move_shovel(screen_to_bench(event.position))
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	_mouse = mb.position
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			stop_scooping()
			stop_stir()
		accept_event()
		return
	# The wheel tilts the blade (down tips it towards pouring), within its limits.
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		tilt_shovel((1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0) * maxf(mb.factor, 1.0))
		accept_event()
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		var cup := cup_at(mb.position)
		if not shovel.is_empty() and not shovel.tipping():
			empty_shovel_back()
		elif cup >= 0:
			scoop_back(cup)
		accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	set_hand(screen_to_bed(mb.position))
	var empty := shovel.is_empty() and not shovel.tipping()
	if book_rect().has_point(mb.position):
		open_book()
	elif supply_at(mb.position) >= 0:
		start_scooping(supply_at(mb.position))
	elif empty and cup_at(mb.position) >= 0:
		tip_cup(cup_at(mb.position))
	elif empty and crucible_rect().grow(12.0).has_point(mb.position):
		start_stir()
	else:
		tip()
	accept_event()


## The line under the bench that names the controls for what is in hand (as smelting's line under
## the furnace does).
func controls_hint() -> String:
	if stirring:
		return "Stirring: move the mouse through the charge. Let go of left click to stop."
	if shovel.tipping():
		return "Tipping the shovel out"
	if not shovel.is_empty():
		return "Left click over a cup: tip the shovel into it     Right click: empty it back     Mouse wheel: tilt     Hold left click in its supply: more"
	return "Hold left click in a supply: fill the shovel     Left click a cup: tip it into the bin     Hold left click in the bin: stir     Space: tip the charge out"


func _unhandled_input(event: InputEvent) -> void:
	if accepting_input() and not book_open and CraftMinigame.is_space_press(event):
		finish()
		get_viewport().set_input_as_handled()


# --- Layout -------------------------------------------------------------------------------------

func _work_area() -> Rect2:
	return Rect2(Vector2(0, 70), Vector2(maxf(size.x - PANEL_WIDTH - 20.0, 400.0), maxf(size.y - 110.0, 300.0)))


# The bench in bench units (x right, y down; the mixing bin's rim is y 0, the bin runs from x 0 to
# bin_width). The physics (the shovel and its grains) works in these units and never depends on
# the screen; the drawing maps them onto the work area with one uniform scale.

## The mixing bin.
func bin_box() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(cfg.bin_width, cfg.bin_depth()))


## Supply tub of ingredient `kind`, left of the bin.
func supply_box(kind: int) -> Rect2:
	return Rect2(Vector2(cfg.supply_left + kind * (cfg.supply_width + cfg.supply_gap), cfg.supply_top), Vector2(cfg.supply_width, cfg.supply_depth))


## Measuring cup `cup` (its rim at the top), on its scale above the bin.
func cup_box(cup: int) -> Rect2:
	var x := cup_column(cup) * cfg.cell_units()
	return Rect2(Vector2(x - cfg.cup_width * 0.5, cfg.cup_top), Vector2(cfg.cup_width, cfg.cup_height))


## Where the shovel may go, and what the drawing fits on screen.
func bench_bounds() -> Rect2:
	var left := cfg.supply_left - 12.0
	var right := cfg.bin_width + 34.0
	var top := cfg.cup_top - 58.0
	return Rect2(Vector2(left, top), Vector2(right - left, cfg.floor_y - top))


## Top of the powder in the mixing bin at x (bench units, y down).
func bin_surface_y(x: float) -> float:
	var col := clampi(int(x / cfg.cell_units()), 0, bed.cols - 1)
	return cfg.bin_depth() - bed.heights[col] * cfg.cell_units()


## Screen pixels per bench unit.
func bench_scale() -> float:
	var area := _work_area()
	var b := bench_bounds()
	return minf(area.size.x / b.size.x, (area.size.y - 30.0) / b.size.y)


func bench_to_screen(p: Vector2) -> Vector2:
	var area := _work_area()
	var b := bench_bounds()
	var k := bench_scale()
	var origin := Vector2(area.position.x + (area.size.x - b.size.x * k) * 0.5, area.position.y) - b.position * k
	return origin + p * k


func screen_to_bench(p: Vector2) -> Vector2:
	var area := _work_area()
	var b := bench_bounds()
	var k := bench_scale()
	var origin := Vector2(area.position.x + (area.size.x - b.size.x * k) * 0.5, area.position.y) - b.position * k
	return (p - origin) / k


func _bench_rect(r: Rect2) -> Rect2:
	var a := bench_to_screen(r.position)
	return Rect2(a, bench_to_screen(r.end) - a)


func cell_size() -> float:
	return cfg.cell_units() * bench_scale()


func crucible_rect() -> Rect2:
	return _bench_rect(bin_box())


## The supply of ingredient `kind` on screen.
func supply_rect(kind: int) -> Rect2:
	return _bench_rect(supply_box(kind))


func supply_at(at: Vector2) -> int:
	for k in mix.kinds():
		if supply_rect(k).grow(6.0).has_point(at):
			return k
	return -1


## The body of measuring cup `cup` on screen (on its scale, above the bin).
func cup_rect(cup: int) -> Rect2:
	return _bench_rect(cup_box(cup))


## The scale cup `cup` stands on, with its readout.
func scale_rect(cup: int) -> Rect2:
	var r := cup_rect(cup)
	var over := cfg.scale_overhang * bench_scale()
	return Rect2(Vector2(r.position.x - over, r.end.y + 2.0), Vector2(r.size.x + over * 2.0, maxf(r.size.y * 0.42, 30.0)))


func cup_at(at: Vector2) -> int:
	for c in cup_kind.size():
		if cup_rect(c).grow(8.0).has_point(at):
			return c
	return -1


## The little recipe book lying on the bench, bottom left.
func book_rect() -> Rect2:
	var area := _work_area()
	return Rect2(Vector2(area.position.x + 30.0, area.end.y - 76.0), Vector2(104.0, 76.0))


## The open book, over the bench (the painted spread keeps its own proportions).
func book_open_rect() -> Rect2:
	var book := AlloyingArt.tex(AlloyingArt.BOOK_OPEN)
	if book != null:
		var aspect := book.get_size().x / book.get_size().y
		var bw := minf(size.x - 80.0, (size.y - 100.0) * aspect)
		var bh := bw / aspect
		return Rect2((size - Vector2(bw, bh)) * 0.5 - Vector2(0, 14), Vector2(bw, bh))
	var w := minf(size.x - 80.0, 1100.0)
	var h := minf(size.y - 70.0, 600.0)
	return Rect2((size - Vector2(w, h)) * 0.5 - Vector2(0, 14), Vector2(w, h))


func _book_arrow_rect(dir: int) -> Rect2:
	var r := book_open_rect()
	if AlloyingArt.tex(AlloyingArt.BOOK_OPEN) != null:
		# Beside the painted book, level with the bottom of its pages.
		var page := book_page_rect(0 if dir < 0 else 1)
		var x := r.position.x - 52.0 if dir < 0 else r.end.x + 12.0
		return Rect2(Vector2(x, page.end.y - 32.0), Vector2(40.0, 32.0))
	var x := r.position.x + 18.0 if dir < 0 else r.end.x - 58.0
	return Rect2(Vector2(x, r.end.y - 50.0), Vector2(40.0, 32.0))


## Where page `side` (0 left, 1 right) of the open book is written: the painted page's writing
## area, or the old drawn page less its margins.
func book_page_rect(side: int) -> Rect2:
	var r := book_open_rect()
	var book := AlloyingArt.tex(AlloyingArt.BOOK_OPEN)
	if book != null:
		var k := r.size.x / book.get_size().x
		var a: Rect2 = AlloyingArt.BOOK_PAGES[side]
		return Rect2(r.position + a.position * k, a.size * k)
	var half := r.size.x * 0.5
	return Rect2(r.position + Vector2(side * half, 0), Vector2(half, r.size.y)).grow_individual(-28, -24, -28, -24)


func bed_to_screen(p: Vector2) -> Vector2:
	var cr := crucible_rect()
	var cs := cell_size()
	return Vector2(cr.position.x + p.x * cs, cr.end.y - p.y * cs)


func screen_to_bed(p: Vector2) -> Vector2:
	var cr := crucible_rect()
	var cs := cell_size()
	return Vector2((p.x - cr.position.x) / cs, (cr.end.y - p.y) / cs)


func _build_buttons() -> void:
	_tip_button = _button("Tip out the charge (Space)", finish)
	_down_button = _button("Put it down for later", put_down)
	_empty_button = _button("Empty the bin back to the supply", func() -> void: return_bin())
	for c in cup_kind.size():
		var cup := c
		var b := _button("Dump back", func() -> void: dump_cup(cup))
		b.tooltip_text = "Pour cup %d back into its supply." % (c + 1)
		b.add_theme_font_size_override("font_size", 13)
		if _style_dump_tag(b):
			_dump_buttons.append(b)
			continue
		# Placeholder look: a small wooden tag beside the cup, so it reads as a button on the bench.
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := StyleBoxFlat.new()
			box.bg_color = {"normal": Color(0.32, 0.25, 0.18), "hover": Color(0.42, 0.33, 0.22),
				"pressed": Color(0.25, 0.2, 0.15), "disabled": Color(0.2, 0.18, 0.16, 0.6)}[state]
			box.border_color = Color(0.6, 0.5, 0.36)
			box.set_border_width_all(1)
			box.set_corner_radius_all(4)
			b.add_theme_stylebox_override(state, box)
		_dump_buttons.append(b)
	_place_buttons()
	resized.connect(_place_buttons)


## The painted parchment tag (blank) as the Dump back button's look, its words live on top.
## False without the art.
func _style_dump_tag(b: Button) -> bool:
	var tag := AlloyingArt.tex(AlloyingArt.TAG)
	if tag == null:
		return false
	var card := AlloyingArt.TAG_CARD
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxTexture.new()
		box.texture = tag
		box.modulate_color = {"normal": Color.WHITE, "hover": Color(1.12, 1.08, 0.95), "pressed": Color(0.85, 0.8, 0.72),
			"disabled": Color(1, 1, 1, 0.5)}[state]
		# The words sit on the card, clear of the string (the margins scale with the button).
		box.content_margin_left = card.position.x * DUMP_TAG_SCALE
		box.content_margin_top = card.position.y * DUMP_TAG_SCALE
		box.content_margin_right = (tag.get_width() - card.end.x) * DUMP_TAG_SCALE
		box.content_margin_bottom = (tag.get_height() - card.end.y) * DUMP_TAG_SCALE
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(0.27, 0.18, 0.1))
	b.add_theme_color_override("font_disabled_color", Color(0.27, 0.18, 0.1, 0.55))
	b.add_theme_font_size_override("font_size", 12)
	return true


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	add_child(b)
	return b


func _place_buttons() -> void:
	var x := size.x - PANEL_WIDTH
	_tip_button.position = Vector2(x, size.y - 104)
	_tip_button.size = Vector2(PANEL_WIDTH - 24, 40)
	_down_button.position = Vector2(x, size.y - 56)
	_down_button.size = Vector2(PANEL_WIDTH - 24, 36)
	_empty_button.position = Vector2(x, size.y - 150)
	_empty_button.size = Vector2(PANEL_WIDTH - 24, 36)
	for c in _dump_buttons.size():
		var r := cup_rect(c)
		var tag := AlloyingArt.tex(AlloyingArt.TAG)
		if tag != null:
			var ts := tag.get_size() * DUMP_TAG_SCALE
			_dump_buttons[c].position = Vector2(r.end.x + r.size.y * 0.18 + 8.0, r.position.y + r.size.y * 0.5 - ts.y * 0.5)
			_dump_buttons[c].size = ts
		else:
			_dump_buttons[c].position = Vector2(r.end.x + r.size.y * 0.18 + 22.0, r.position.y + r.size.y * 0.5 - 14.0)
			_dump_buttons[c].size = Vector2(84, 28)
	_refresh_buttons()


func _refresh_buttons() -> void:
	if _empty_button == null:
		return
	var option := bin_return_option()
	_empty_button.text = ("Transmute it back apart (%d mana)" % ceili(option.mana)) if option.transmute else "Empty the bin back to the supply"
	_empty_button.disabled = bed.filled() + bed.falling.size() == 0
	_empty_button.tooltip_text = option.reason if not option.ok else ""
	for c in _dump_buttons.size():
		_dump_buttons[c].disabled = cup_cells[c] <= 0
	for b: Button in [_tip_button, _down_button, _empty_button] + _dump_buttons:
		b.visible = not book_open


# --- Drawing (Morrie's painted art via AlloyingArt; the old shapes without it) ---------------

func _draw() -> void:
	if bed == null:
		return
	var font := MinigameArt.font()
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), Color(0.09, 0.08, 0.1))
	draw_string(font, Vector2(18, 26), message, HORIZONTAL_ALIGNMENT_LEFT, size.x - PANEL_WIDTH - 30, 17, Color(0.95, 0.92, 0.85))
	draw_string(font, Vector2(18, 48), "%s alloy: fill the shovel in a supply, tip it into a cup to weigh it, tip the cups into the bin, stir, Space to tip it out." % mix.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PANEL_WIDTH - 30, 13, Color(0.7, 0.72, 0.78))
	for k in mix.kinds():
		_draw_supply(k, font)
	_draw_crucible(font)
	for c in cup_kind.size():
		_draw_scale(c, font)
		if c != tipping:
			_draw_cup(c, cup_rect(c), 0.0, font)
	_draw_falling()
	_draw_carried(font)
	_draw_paddle()
	_draw_shovel(font)
	_draw_book_closed(font)
	_draw_controls_hint(font)
	_draw_panel(font)
	if book_open:
		_draw_book_open(font)


func _draw_supply(k: int, font: Font) -> void:
	var r := supply_rect(k)
	var col := mix.colour(k)
	var lit := scooping and shovel.supply_under() == k
	var top := _draw_supply_art(k, r, lit)
	if top < INF:
		draw_string(font, Vector2(r.position.x - 10, minf(r.position.y, top) - 8), mix.label(k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 20, 15, Color(0.95, 0.92, 0.85))
		draw_string(font, Vector2(r.position.x - 20, r.end.y + 24), "Hold left click: scoop", HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 40, 12, Color(0.85, 0.8, 0.7, 0.85))
		return
	# A wooden supply tub heaped with the ingredient's grains (placeholder), the size the shovel
	# picks them up.
	var gr := cfg.grain_radius * bench_scale()
	draw_rect(r, UiTokens.ALLOY_TUB)
	var heap := Rect2(r.position + Vector2(4, 4), r.size - Vector2(8, 8))
	draw_rect(Rect2(heap.position + Vector2(0, gr), heap.size - Vector2(0, gr)), col.darkened(0.15))
	var step := gr * 1.7
	var rows := int(heap.size.y / step)
	for j in rows:
		var n := int(heap.size.x / step)
		for i in n:
			var h := float((i * 37 + j * 91 + k * 13) % 17) / 16.0
			var c := heap.position + Vector2((i + 0.5 + (0.5 if j % 2 else 0.0)) * step, heap.end.y - (j + 0.5) * step)
			if c.x > heap.end.x - gr * 0.5:
				continue
			draw_circle(c, gr, col.lightened(0.12 * h).darkened(0.1 * (1.0 - h)))
	draw_rect(r, Color(1, 0.85, 0.45) if lit else UiTokens.ALLOY_TUB_RIM, false, 3.0 if lit else 2.0)
	draw_string(font, Vector2(r.position.x - 10, r.position.y - 8), mix.label(k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 20, 15, Color(0.95, 0.92, 0.85))
	draw_string(font, Vector2(r.position.x - 20, r.end.y + 18), "Hold left click: scoop", HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 40, 12, Color(0.85, 0.8, 0.7, 0.85))


## The painted supply tub (shared by every ingredient) heaped with the ingredient's painted heap,
## planted on the supply's place (where the shovel scoops). Brighter while the shovel scoops in
## it. Returns the top of the heap on screen, or INF without the art (the old shapes are drawn).
func _draw_supply_art(k: int, r: Rect2, lit: bool) -> float:
	var tub := AlloyingArt.tex(AlloyingArt.TUB)
	var heap := AlloyingArt.heap(mix.ingredients[k]) if k < mix.ingredients.size() else null
	if tub == null or heap == null:
		return INF
	var w := r.size.x * 1.12
	var kk := w / tub.get_size().x
	var tr := Rect2(Vector2(r.get_center().x - w * 0.5, r.end.y + 6.0 - tub.get_size().y * kk), tub.get_size() * kk)
	var mod := Color(1.2, 1.12, 0.92) if lit else Color.WHITE
	draw_texture_rect(tub, tr, false, mod)
	var inner := (AlloyingArt.TUB_INNER_X.y - AlloyingArt.TUB_INNER_X.x) * kk
	var hw := inner * 0.88
	var hh := hw * heap.get_size().y / heap.get_size().x
	var base := tr.position.y + AlloyingArt.TUB_RIM_Y * kk
	draw_texture_rect(heap, Rect2(tr.position.x + AlloyingArt.TUB_INNER_X.x * kk + (inner - hw) * 0.5, base - hh, hw, hh), false, mod)
	return base - hh


## Painted grains of ingredient `kind` filling the trapezoid from `y_top` to `y_bot` (left and
## right x at each), in rows of grains `gs` px across: the look of a measured powder. Positions
## come from a fixed pattern, so a fill never shimmers.
func _scatter_grains(kind: int, y_top: float, y_bot: float, top_x: Vector2, bot_x: Vector2, gs: float) -> void:
	var tex := AlloyingArt.grain(mix.ingredients[kind], gs) if kind >= 0 and kind < mix.ingredients.size() else null
	if tex == null or y_bot - y_top < gs * 0.3:
		return
	var step := gs * 0.78
	var row := 0
	var y := y_bot - gs * 0.5
	while y > y_top + gs * 0.2:
		var t := inverse_lerp(y_bot, y_top, y) if y_bot != y_top else 0.0
		var xl := lerpf(bot_x.x, top_x.x, t) + gs * 0.35
		var xr := lerpf(bot_x.y, top_x.y, t) - gs * 0.35
		var x := xl + (step * 0.5 if row % 2 else 0.0)
		var i := 0
		while x <= xr:
			var h := float((i * 37 + row * 91 + kind * 13) % 17) / 16.0
			draw_texture_rect(tex, Rect2(Vector2(x, y) - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false,
					Color(0.85 + 0.15 * h, 0.85 + 0.15 * h, 0.85 + 0.15 * h), (i + row) % 2 == 1)
			x += step
			i += 1
		y -= step * 0.85
		row += 1


## A measuring cup (placeholder): a tapered tin cup with tick marks, filled to its contents.
## `tilt` in radians turns it about its centre (tipping into the bin).
func _draw_cup(c: int, r: Rect2, tilt: float, font: Font) -> void:
	var centre := r.get_center()
	draw_set_transform_matrix(Transform2D(tilt, centre))
	var lit_cup := tipping == c
	if not lit_cup and shovel != null and not shovel.is_empty() and not shovel.tipping():
		var target := shovel.pour_target()
		lit_cup = target.where == &"cup" and target.index == c
	if _draw_cup_art(c, r, lit_cup):
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if tilt == 0.0:
			var label := mix.label(cup_kind[c]) if cup_cells[c] > 0 and cup_kind[c] >= 0 else "empty"
			draw_string(font, Vector2(r.position.x - 40, r.position.y - 10), "Cup %d · %s" % [c + 1, label], HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80, 15, Color(0.92, 0.9, 0.84))
		return
	var hw := r.size.x * 0.5
	var hh := r.size.y * 0.5
	var body := PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw * 0.82, hh), Vector2(-hw * 0.82, hh)])
	draw_colored_polygon(body, Color(0.62, 0.64, 0.68, 0.6))
	var fill := clampf(float(cup_cells[c]) / cfg.cup_capacity_cells(), 0.0, 1.0)
	if cup_cells[c] > 0 and cup_kind[c] >= 0:
		var top := hh - fill * r.size.y
		var t := (top + hh) / r.size.y
		var wt := lerpf(hw, hw * 0.82, t)
		var col := mix.colour(cup_kind[c])
		draw_colored_polygon(PackedVector2Array([Vector2(-wt, top), Vector2(wt, top), Vector2(hw * 0.82, hh), Vector2(-hw * 0.82, hh)]), col)
		draw_line(Vector2(-wt, top), Vector2(wt, top), col.lightened(0.25), 2.0)
	for i in range(1, 5):
		var y := hh - r.size.y * i / 5.0
		draw_line(Vector2(-hw * 0.95 + 4, y), Vector2(-hw * 0.95 + 16, y), Color(0.85, 0.85, 0.9, 0.7), 1.5)
	body.append(body[0])
	var lit := tipping == c
	if not lit and shovel != null and not shovel.is_empty() and not shovel.tipping():
		var at := shovel.pour_target()
		lit = at.where == &"cup" and at.index == c
	draw_polyline(body, Color(1, 0.85, 0.45) if lit else Color(0.78, 0.8, 0.86), 3.0 if lit else 2.0)
	# Handle and pouring lip.
	draw_arc(Vector2(hw + 6, -hh * 0.15), hh * 0.36, -PI * 0.5, PI * 0.5, 12, Color(0.78, 0.8, 0.86), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-hw, -hh), Vector2(-hw - 12, -hh - 8), Vector2(-hw + 6, -hh)]), Color(0.78, 0.8, 0.86))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if tilt == 0.0:
		var name := mix.label(cup_kind[c]) if cup_cells[c] > 0 and cup_kind[c] >= 0 else "empty"
		draw_string(font, Vector2(r.position.x - 40, r.position.y - 10), "Cup %d · %s" % [c + 1, name], HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80, 15, Color(0.92, 0.9, 0.84))


## The painted glass cup (spout left, handle right) in the cup's local frame (its centre at the
## origin, already turned by the tilt): the glass, the contents up to the live fill as painted
## grains of what it holds, the glass again faintly over them, and a gold edge while it is the
## pour target. False without the art.
func _draw_cup_art(c: int, r: Rect2, lit: bool) -> bool:
	var cup := AlloyingArt.tex(AlloyingArt.CUP)
	if cup == null:
		return false
	var k := r.size.y / AlloyingArt.CUP_BODY.size.y
	var o := -AlloyingArt.CUP_BODY.get_center() * k
	var full := Rect2(o, cup.get_size() * k)
	draw_texture_rect(cup, full, false)
	var fill := clampf(float(cup_cells[c]) / cfg.cup_capacity_cells(), 0.0, 1.0)
	var top_x := AlloyingArt.CUP_IN_TOP_X
	var bot_x := AlloyingArt.CUP_IN_BOTTOM_X
	var y0 := AlloyingArt.CUP_IN_TOP
	var y1 := AlloyingArt.CUP_IN_BOTTOM
	if cup_cells[c] > 0 and cup_kind[c] >= 0:
		var yt := lerpf(y1, y0, fill)
		var t := inverse_lerp(y0, y1, yt)
		var sx := Vector2(lerpf(top_x.x, bot_x.x, t), lerpf(top_x.y, bot_x.y, t))
		var col := mix.colour(cup_kind[c])
		draw_colored_polygon(PackedVector2Array([o + Vector2(sx.x, yt) * k, o + Vector2(sx.y, yt) * k,
			o + Vector2(bot_x.y, y1) * k, o + Vector2(bot_x.x, y1) * k]), Color(col.darkened(0.2), 0.92))
		_scatter_grains(cup_kind[c], o.y + yt * k, o.y + y1 * k, Vector2(o.x, o.x) + sx * k, Vector2(o.x, o.x) + bot_x * k, cell_size() * 1.15)
	draw_texture_rect(cup, full, false, Color(1, 1, 1, 0.32))
	if lit:
		var edge := PackedVector2Array([o + Vector2(top_x.x, y0) * k, o + Vector2(top_x.y, y0) * k,
			o + Vector2(bot_x.y, y1) * k, o + Vector2(bot_x.x, y1) * k, o + Vector2(top_x.x, y0) * k])
		draw_polyline(edge, Color(1, 0.85, 0.45, 0.9), 2.5)
	return true


## The scale under a cup with its live weight readout.
func _draw_scale(c: int, font: Font) -> void:
	var s := scale_rect(c)
	var painted := AlloyingArt.tex(AlloyingArt.SCALE)
	if painted != null:
		# The painted scale (its platform as wide as the old one, the cup standing on its top), the
		# live weight on its blank display.
		var k := s.size.x / (AlloyingArt.SCALE_PLATFORM_X.y - AlloyingArt.SCALE_PLATFORM_X.x)
		var o := Vector2(s.position.x - AlloyingArt.SCALE_PLATFORM_X.x * k, s.position.y - 2.0 - AlloyingArt.SCALE_SEAT_Y * k)
		draw_texture_rect(painted, Rect2(o, painted.get_size() * k), false)
		var display := Rect2(o + AlloyingArt.SCALE_DISPLAY.position * k, AlloyingArt.SCALE_DISPLAY.size * k)
		var fs := clampi(int(display.size.y * 0.62), 11, 22)
		draw_string(font, Vector2(display.position.x, display.get_center().y + fs * 0.36), grams_text(cup_cells[c]), HORIZONTAL_ALIGNMENT_CENTER, display.size.x, fs, Color(0.55, 1.0, 0.55))
		return
	draw_rect(Rect2(s.position, Vector2(s.size.x, 8)), Color(0.55, 0.5, 0.42))
	draw_rect(Rect2(s.position + Vector2(10, 8), Vector2(s.size.x - 20, s.size.y - 8)), Color(0.25, 0.22, 0.2))
	var screen := Rect2(s.position + Vector2(18, 13), Vector2(s.size.x - 36, s.size.y - 18))
	draw_rect(screen, Color(0.08, 0.12, 0.08))
	draw_string(font, Vector2(screen.position.x, screen.position.y + screen.size.y - 6), grams_text(cup_cells[c]), HORIZONTAL_ALIGNMENT_CENTER, screen.size.x, 20, Color(0.55, 1.0, 0.55))


## A cup being tipped into the mixing bin, turned over above where its powder falls.
func _draw_carried(font: Font) -> void:
	var cup := tipping
	if cup < 0:
		return
	var cr := crucible_rect()
	var r := cup_rect(cup)
	var at := Vector2(bed_to_screen(Vector2(tip_column, 0)).x + r.size.x * 0.55, cr.position.y - r.size.y * 0.35)
	_draw_cup(cup, Rect2(at - r.size * 0.5, r.size), -1.1, font)


## The shovel (smelting's painting, facing left; SmeltingView.draw_shovel_art), the grains on it and
## falling from it, the mark where the mouse holds it, what it carries, and, while loaded, a
## dashed line down from where a tip-out would pour. Put aside while stirring.
func _draw_shovel(font: Font) -> void:
	var sh := shovel
	if sh == null:
		return
	var k := bench_scale()
	if not stirring:
		var b := bench_to_screen(sh.pos)
		var blade_px := sh.blade_length * k
		var tex := UiTheme.tex(UiTokens.SMELT_SHOVEL)
		if tex != null:
			SmeltingView.draw_shovel_art(self, tex, b, sh, blade_px)
		else:
			var prof := PackedVector2Array()
			for q in sh._profile():
				prof.append(bench_to_screen(sh.to_world(q.x, q.y)))
			draw_line(prof[0], bench_to_screen(sh.to_world(-sh.half_length() - sh.blade_length * 1.3, sh.heel_height * 2.0)), Color("8a6a40"), 5.0)
			draw_polyline(prof, Color("8a8e92"), 4.0)
	for p in sh.pieces:
		if stirring and p.on_blade:
			continue
		var c := bench_to_screen(p.pos)
		var col := mix.colour(maxi(p.kind, 0))
		var r := p.r * k
		var grain := AlloyingArt.grain(mix.ingredients[p.kind], r * 2.0) if p.kind >= 0 and p.kind < mix.ingredients.size() else null
		if grain != null:
			# The painted grain at the solver's size; `look` (its own variation) shades it.
			var shade := 0.82 + 0.18 * p.look
			draw_texture_rect(grain, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(shade, shade, shade), p.look > 0.5)
			continue
		draw_circle(c, r, col.darkened(0.25))
		draw_circle(c - Vector2(r, r) * 0.15, r * 0.78, col.lightened(0.05 + 0.1 * p.look))
		draw_circle(c - Vector2(r, r) * 0.35, r * 0.25, col.lightened(0.35))
	if stirring:
		return
	var b2 := bench_to_screen(sh.pos)
	if not sh.is_empty() and not sh.tipping():
		var px := bench_to_screen(Vector2(sh.pour_x(), 0)).x
		var top := bench_to_screen(sh.tip()).y
		var at := sh.pour_target()
		var land := crucible_rect().position.y
		if at.where == &"cup":
			land = cup_rect(at.index).position.y
		elif at.where == &"supply":
			land = supply_rect(at.index).position.y
		var ok: bool = at.where != &"bin"
		draw_dashed_line(Vector2(px, top), Vector2(px, maxf(land, top)), UiTokens.ALLOY_POUR_LINE if ok else Color(1.0, 0.45, 0.35, 0.6), 2.0, 6.0)
	var hand_at := bench_to_screen(sh.target)
	if hand_at.distance_to(b2) > 6.0:
		draw_arc(hand_at, 6.0, 0, TAU, 16, UiTokens.ALLOY_HAND, 2.0)
	if (not sh.is_empty() or scooping) and not sh.tipping():
		var blade_px2 := sh.blade_length * k
		# Above the blade, clear of the cup labels and the tub names under it.
		draw_string(font, Vector2(b2.x - blade_px2, b2.y - blade_px2 * 0.55 - 6.0), shovel_label(), HORIZONTAL_ALIGNMENT_CENTER, blade_px2 * 2.0, 13, Color(0.8, 0.8, 0.84))


## The controls line under the bench (as smelting's under the furnace): always drawn while the
## step runs; what it says follows what is in hand.
func _draw_controls_hint(font: Font) -> void:
	if not running:
		return
	var area := _work_area()
	draw_string(font, Vector2(area.position.x + 150.0, area.end.y + 26.0), controls_hint(), HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 160.0, 15, UiTokens.ALLOY_HINT)


func _draw_crucible(font: Font) -> void:
	var cr := crucible_rect()
	var cs := cell_size()
	var bin := AlloyingArt.tex(AlloyingArt.BIN)
	var right := cr.end.x
	if bin != null:
		# The painted bin as the backplate: its inside fitted to the bed.
		var sc := cr.size / AlloyingArt.BIN_INNER.size
		var br := Rect2(cr.position - AlloyingArt.BIN_INNER.position * sc, bin.get_size() * sc)
		draw_texture_rect(bin, br, false)
		right = br.end.x
	else:
		draw_rect(cr.grow(6.0), Color(0.3, 0.28, 0.3))
		draw_rect(cr, Color(0.13, 0.12, 0.13))
	# Each cell: its blended colour (the mix as the simulation has it) and, with the art, one painted
	# grain over it whose material is drawn by the cell's own shares (a fixed pick per cell).
	var grains: Array[Texture2D] = []
	if bin != null:
		for k in mix.kinds():
			grains.append(AlloyingArt.grain(mix.ingredients[k], cs * 1.3))
	for c in bed.cols:
		for r in bed.heights[c]:
			var s := bed.cell(c, r)
			var colour := Color(0, 0, 0)
			for k in mix.kinds():
				colour += mix.colour(k) * s[k]
			colour.a = 1.0
			var speckle := 0.9 + 0.1 * float(((c * 73 + r * 151) % 17)) / 16.0
			colour = Color(colour.r * speckle, colour.g * speckle, colour.b * speckle)
			var cell := Rect2(cr.position.x + c * cs, cr.end.y - (r + 1) * cs, cs + 0.5, cs + 0.5)
			if grains.is_empty():
				draw_rect(cell, colour)
				continue
			draw_rect(cell, colour.darkened(0.05))
			var pick := fposmod(sin(c * 12.9898 + r * 78.233) * 43758.5453, 1.0)
			var kind := mix.kinds() - 1
			var acc := 0.0
			for k in mix.kinds():
				acc += s[k]
				if pick < acc:
					kind = k
					break
			if grains[kind] != null:
				# A small fixed offset and turn per cell so the grains do not line up in a weave.
				var jig := fposmod(sin(c * 39.346 + r * 11.135) * 24634.6345, 1.0)
				var off := Vector2(jig - 0.5, fposmod(jig * 7.0, 1.0) - 0.5) * cs * 0.35
				draw_texture_rect(grains[kind], Rect2(cell.get_center() + off - Vector2(cs, cs) * 0.65, Vector2(cs, cs) * 1.3), false,
						Color(speckle, speckle, speckle), jig > 0.5)
	var fy := cr.end.y - cfg.fill_rows * cs
	var x := cr.position.x
	while x < cr.end.x:
		draw_line(Vector2(x, fy), Vector2(minf(x + 10.0, cr.end.x), fy), Color(1, 0.85, 0.45, 0.8), 2.0)
		x += 18.0
	draw_string(font, Vector2(right + 10, fy + 5), "fill line", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.85, 0.45, 0.8))
	draw_string(font, Vector2(right + 10, cr.end.y - 26), "Mixing bin", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.9, 0.84))
	draw_string(font, Vector2(right + 10, cr.end.y - 8), grams_text(bed.filled()), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 1.0, 0.55))


func _draw_falling() -> void:
	var cs := cell_size()
	for g in bed.falling:
		var col := clampi(int(g.x), 0, bed.cols - 1)
		var top := bed_to_screen(Vector2(g.x, g.y0)).y
		var land := bed_to_screen(Vector2(g.x, bed.heights[col])).y
		var y := lerpf(top, land, clampf(g.t / maxf(cfg.fall_seconds, 0.001), 0.0, 1.0))
		var grain := AlloyingArt.grain(mix.ingredients[g.kind], cs * 0.6) if g.kind >= 0 and g.kind < mix.ingredients.size() else null
		if grain != null:
			draw_texture_rect(grain, Rect2(bed_to_screen(Vector2(g.x, 0)).x - cs * 0.3, y, cs * 0.6, cs * 0.6), false)
			continue
		draw_rect(Rect2(bed_to_screen(Vector2(g.x, 0)).x - cs * 0.3, y, cs * 0.6, cs * 0.6), mix.colour(g.kind).lightened(0.15))


func _draw_paddle() -> void:
	if not stirring:
		return
	var p := bed_to_screen(paddle)
	var rad := cfg.paddle_radius * cell_size()
	# Rascal's paw and spoon: the stirring pose while the paddle moves, the resting one while it is
	# held still (with a little hysteresis so it does not flicker); the bowl sits where the paddle
	# is, as big as its reach. A faint ring keeps the reach readable.
	var speed := paddle_vel.length() / maxf(paddle_max_speed(), 0.001)
	if speed > 0.18:
		_paw_stirring = true
	elif speed < 0.07:
		_paw_stirring = false
	var paw := AlloyingArt.tex(AlloyingArt.PAW_ACTIVE if _paw_stirring else AlloyingArt.PAW_REST)
	if paw != null:
		draw_arc(p, rad, 0.0, TAU, 40, Color(0.95, 0.85, 0.6, 0.3), 1.5)
		var k := rad * 1.3 / AlloyingArt.PAW_BOWL_WIDTH
		var bowl := AlloyingArt.PAW_BOWL_ACTIVE if _paw_stirring else AlloyingArt.PAW_BOWL_REST
		draw_texture_rect(paw, Rect2(p - bowl * k, paw.get_size() * k), false)
		return
	var colour := Color(0.72, 0.58, 0.38) if stirring else Color(0.72, 0.58, 0.38, 0.45)
	draw_line(p, p + Vector2(18, -crucible_rect().size.y * 0.7), colour.darkened(0.2), 6.0)
	draw_arc(p, rad, 0.0, TAU, 32, colour, 3.0 if stirring else 2.0)


## The closed recipe book on the bench (placeholder: a small leather book with a clasp).
func _draw_book_closed(font: Font) -> void:
	var r := book_rect()
	var closed := AlloyingArt.tex(AlloyingArt.BOOK_CLOSED)
	if closed != null:
		# The painted book, fitted inside its place on the bench (where a click opens it).
		var k := minf(r.size.x / closed.get_size().x, r.size.y / closed.get_size().y)
		var br := Rect2(r.get_center() - closed.get_size() * k * 0.5, closed.get_size() * k)
		draw_texture_rect(closed, br, false)
		var cover := Rect2(br.position + AlloyingArt.BOOK_COVER.position * k, AlloyingArt.BOOK_COVER.size * k)
		draw_string(font, Vector2(cover.position.x, cover.get_center().y + 4), "Alloys", HORIZONTAL_ALIGNMENT_CENTER, cover.size.x, 11, Color(0.95, 0.82, 0.5))
		draw_string(font, Vector2(r.position.x - 10, r.end.y + 16), "Recipe book (click)", HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 20, 11, Color(0.7, 0.72, 0.78))
		return
	draw_rect(Rect2(r.position + Vector2(6, 6), r.size), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(r.position + Vector2(r.size.x - 10, 4), Vector2(8, r.size.y - 8)), Color(0.92, 0.88, 0.76))
	draw_rect(Rect2(r.position, Vector2(r.size.x - 6, r.size.y)), Color(0.42, 0.2, 0.14))
	draw_rect(Rect2(r.position, Vector2(12, r.size.y)), Color(0.3, 0.13, 0.09))
	draw_rect(Rect2(r.position + Vector2(22, 12), Vector2(r.size.x - 40, r.size.y - 24)), Color(0.8, 0.62, 0.3), false, 1.5)
	draw_rect(Rect2(Vector2(r.end.x - 14, r.get_center().y - 6), Vector2(10, 12)), Color(0.8, 0.62, 0.3))
	draw_string(font, Vector2(r.position.x + 16, r.get_center().y + 5), "Alloys", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 22, 14, Color(0.95, 0.85, 0.6))
	draw_string(font, Vector2(r.position.x - 10, r.end.y + 16), "Recipe book (click)", HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 20, 11, Color(0.7, 0.72, 0.78))


## The open recipe book: two alloys a spread, each a table of Quality tier by grade.
func _draw_book_open(font: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var r := book_open_rect()
	var painted := AlloyingArt.tex(AlloyingArt.BOOK_OPEN)
	if painted != null:
		# The painted blank spread; every word on it is live text.
		draw_texture_rect(painted, r, false)
		var ink_p := Color(0.22, 0.16, 0.1)
		var faint_p := Color(0.45, 0.37, 0.28)
		var all := book_entries()
		for side in 2:
			var i := book_spread * 2 + side
			if i < all.size():
				_draw_book_page(all[i], book_page_rect(side), font, ink_p, faint_p)
		draw_string(font, Vector2(r.position.x, r.end.y + 30), "Click or press Escape to close the book.", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, Color(0.92, 0.9, 0.84))
		if book_spreads() > 1:
			for dir in [-1, 1]:
				var a := _book_arrow_rect(dir)
				draw_rect(a, Color(0.6, 0.5, 0.38, 0.8))
				draw_string(font, a.position + Vector2(0, 22), "<" if dir < 0 else ">", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 18, ink_p)
		return
	draw_rect(r.grow(10.0), Color(0.36, 0.17, 0.11))
	var half := r.size.x * 0.5
	var ink := Color(0.22, 0.16, 0.1)
	var faint := Color(0.45, 0.37, 0.28)
	var entries := book_entries()
	for side in 2:
		var page := Rect2(r.position + Vector2(side * half, 0), Vector2(half, r.size.y))
		draw_rect(page, Color(0.93, 0.88, 0.76) if side == 0 else Color(0.9, 0.85, 0.72))
		var i := book_spread * 2 + side
		if i >= entries.size():
			continue
		_draw_book_page(entries[i], page.grow_individual(-28, -24, -28, -24), font, ink, faint)
	draw_line(Vector2(r.position.x + half, r.position.y), Vector2(r.position.x + half, r.end.y), Color(0.6, 0.5, 0.38), 3.0)
	draw_string(font, Vector2(r.position.x, r.end.y + 36), "Click or press Escape to close the book.", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, Color(0.92, 0.9, 0.84))
	if book_spreads() > 1:
		for dir in [-1, 1]:
			var a := _book_arrow_rect(dir)
			draw_rect(a, Color(0.6, 0.5, 0.38, 0.7))
			draw_string(font, a.position + Vector2(0, 22), "<" if dir < 0 else ">", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 18, ink)


func _draw_book_page(e: Dictionary, area: Rect2, font: Font, ink: Color, faint: Color) -> void:
	# Narrower pages (the painted book) set the words smaller, never below a readable size.
	var f := clampf(area.size.x / 500.0, 0.72, 1.0)
	var illus := AlloyingArt.charge_illustration(e.alloy)
	var title_w := area.size.x
	if illus != null:
		# The alloy charge's painted illustration in the page's top corner, beside the name.
		var side := area.size.x * 0.26
		draw_texture_rect(illus, Rect2(Vector2(area.end.x - side, area.position.y - side * 0.12), Vector2(side, side)), false)
		title_w = area.size.x - side - 6.0
	var y := area.position.y + 24.0 * maxf(f, 0.85)
	draw_string(font, Vector2(area.position.x, y), e.name, HORIZONTAL_ALIGNMENT_LEFT, title_w, roundi(30 * f), ink)
	y += 30.0 * f
	draw_string(font, Vector2(area.position.x, y), "By weight, %: " + " : ".join(e.ingredients), HORIZONTAL_ALIGNMENT_LEFT, title_w if illus != null else area.size.x, roundi(17 * f), faint)
	y += 38.0 * f
	if illus != null:
		y = maxf(y, area.position.y + area.size.x * 0.26 * 0.9)
	var label_w := minf(120.0, area.size.x * 0.27)
	var grades: Array = e.grades
	var col_w := (area.size.x - label_w) / maxf(grades.size(), 1.0)
	var short := col_w < 70.0
	if short:
		draw_string(font, Vector2(area.position.x, y), "Grade", HORIZONTAL_ALIGNMENT_LEFT, label_w, roundi(17 * f), ink)
	for j in grades.size():
		draw_string(font, Vector2(area.position.x + label_w + j * col_w, y), ("" if short else "Grade ") + CraftGrade.letter(grades[j]), HORIZONTAL_ALIGNMENT_CENTER, col_w, roundi(17 * f), ink)
	y += 8.0
	draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), faint, 1.0)
	var row_h := clampf((area.end.y - y - 36.0) / maxf(e.rows.size(), 1.0), 22.0, 58.0)
	for row: Dictionary in e.rows:
		y += row_h
		draw_string(font, Vector2(area.position.x, y - 10), row.label, HORIZONTAL_ALIGNMENT_LEFT, label_w, roundi(18 * f), ink)
		var cells: Array = row.cells
		for j in cells.size():
			draw_string(font, Vector2(area.position.x + label_w + j * col_w, y - 10), cells[j], HORIZONTAL_ALIGNMENT_CENTER, col_w, roundi(18 * f), faint if row.blank else ink)
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(faint, 0.4), 1.0)
	draw_string(font, Vector2(area.position.x, area.end.y - 4), "%s  not decided yet" % BLANK, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, roundi(15 * f), faint)


func _draw_panel(font: Font) -> void:
	var x := size.x - PANEL_WIDTH
	var w := PANEL_WIDTH - 24.0
	draw_rect(Rect2(Vector2(x - 12, 60), Vector2(PANEL_WIDTH, size.y - 70)), Color(0.13, 0.12, 0.15, 0.95))
	var y := 88.0
	draw_string(font, Vector2(x, y), "In the mixing bin", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.92, 0.85))
	y += 12.0
	var settled := bed.settled_shares()
	var air := bed.in_flight()
	var n := maxf(float(bed.filled()), 1.0)
	for k in mix.kinds():
		y += 22.0
		draw_string(font, Vector2(x, y), ratio_bar_label(k), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.85, 0.85, 0.88))
		y += 6.0
		var bar := Rect2(Vector2(x, y), Vector2(w, 14))
		draw_rect(bar, Color(0.2, 0.2, 0.22))
		if show_ratio_target:
			var band0 := clampf(targets[k] - ratio_tolerance, 0.0, 1.0)
			var band1 := clampf(targets[k] + ratio_tolerance, 0.0, 1.0)
			draw_rect(Rect2(Vector2(x + band0 * w, y - 3), Vector2((band1 - band0) * w, 20)), Color(1, 0.82, 0.35, 0.35))
		draw_rect(Rect2(bar.position, Vector2(settled[k] * w, 14)), mix.colour(k).lightened(0.15))
		var ghost := clampf(air[k] / n, 0.0, 1.0 - settled[k])
		if ghost > 0.0:
			draw_rect(Rect2(Vector2(x + settled[k] * w, y), Vector2(ghost * w, 14)), mix.colour(k).lightened(0.15), false, 1.0)
		if show_ratio_target:
			draw_line(Vector2(x + targets[k] * w, y - 4), Vector2(x + targets[k] * w, y + 18), Color(1, 0.85, 0.45), 2.0)
		y += 18.0
	y += 26.0
	var fill := float(bed.filled()) / cfg.fill_cells()
	draw_string(font, Vector2(x, y), "Charge  %d%% of the fill line" % roundi(fill * 100.0), HORIZONTAL_ALIGNMENT_LEFT, w, 14, Color(0.85, 0.85, 0.88))
	y += 8.0
	draw_rect(Rect2(Vector2(x, y), Vector2(w, 10)), Color(0.2, 0.2, 0.22))
	draw_rect(Rect2(Vector2(x, y), Vector2(clampf(fill / cfg.capacity_share, 0.0, 1.0) * w, 10)), Color(0.6, 0.6, 0.66))
	var line_x := x + w / cfg.capacity_share
	draw_line(Vector2(line_x, y - 3), Vector2(line_x, y + 13), Color(1, 0.85, 0.45), 2.0)
	y += 40.0
	var empty := bed.filled() == 0
	draw_string(font, Vector2(x, y), "Evenness  %s  (fully mixed at %d%%)" % ["-" if empty else "%d%%" % roundi(evenness_now * 100.0), roundi(evenness_full * 100.0)],
			HORIZONTAL_ALIGNMENT_LEFT, w, 14, Color(0.85, 0.85, 0.88))
	y += 8.0
	draw_rect(Rect2(Vector2(x, y), Vector2(w, 14)), Color(0.2, 0.2, 0.22))
	var mq := mix_quality()
	if not empty:
		draw_rect(Rect2(Vector2(x, y), Vector2(evenness_now * w, 14)), Color(0.35, 0.65, 0.45).lerp(Color(0.85, 0.75, 0.3), 1.0 - mq))
	draw_line(Vector2(x + evenness_full * w, y - 4), Vector2(x + evenness_full * w, y + 18), Color(1, 0.85, 0.45), 2.0)
	y += 44.0
	draw_string(font, Vector2(x, y), "Precision so far  %d%%" % roundi(precision_now() * 100.0), HORIZONTAL_ALIGNMENT_LEFT, w, 15, Color(0.95, 0.92, 0.85))
	y += 22.0
	draw_string(font, Vector2(x, y), "Time  %.1f s  (par %.0f s)" % [elapsed(), context.par_seconds], HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.72, 0.78))
	var heavy := handling.describe()
	if heavy != "":
		y += 22.0
		draw_string(font, Vector2(x, y), heavy, HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.95, 0.7, 0.5))
	y += 26.0
	if context.stamina != null and not context.practice:
		draw_string(font, Vector2(x, y), "Stamina  %d / %d" % [roundi(context.stamina.current), roundi(context.stamina.capacity())],
				HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.72, 0.78))
