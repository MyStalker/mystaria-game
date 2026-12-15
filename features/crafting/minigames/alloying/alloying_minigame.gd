class_name AlloyingMinigame
extends CraftMinigame
## Alloying (spec section 6): a short stage before smelting. Measure the ingredients, tip them into
## the mixing bin, stir them until the charge is even, then tip it out as an alloy charge for the
## furnace. Both the proportions and the evenness make up precision.
##
## The bench (Stalker's playtest, Dec 15): three containers.
##   Cups   two measuring cups, each on a scale that weighs it live. A cup holds one ingredient
##          at a time: hold left click on a supply and drag onto a cup to scoop into it. A cup
##          can be dumped back into its supply at any time (its button) and right click scoops a
##          little back out. Cups never mix: pouring a second ingredient into a cup is refused.
##   Bin    the mixing crucible. Drag a cup onto it (hold left click) to tip the cup in; the
##          grains fall where the cup is held. "Empty the bin" returns its contents to the supply
##          only while it holds one ingredient; once a second one is in (a crumb of coal in the
##          iron) it cannot go back, unless Rascal has learned transmutation, which separates it
##          back into the supplies for mana.
##   Mix    hold left click in the bin and move the mouse: the paddle blends what it passes
##          through. A heavy charge (Adamantite) drags the paddle: half speed, slow to get going.
##   Tip    Space (or the button) tips the charge out and ends the step.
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

## Ingredient being scooped from its supply, or -1, and the cup it goes into.
var pouring: int = -1
var pour_cup: int = -1
var _pour_acc: float = 0.0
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

## What the mouse is carrying while left click is held: {"what": &"supply"|&"cup", "index": i}.
var _carry: Dictionary = {}
## What the carried thing is over (so a refusal is said once, not every frame).
var _carry_over: String = ""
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
	set_score_weights(cfg.speed_weight, cfg.precision_weight)
	message = _hint()
	_build_buttons()


func _tick(dt: float) -> void:
	_sound_cooldown = maxf(_sound_cooldown - dt, 0.0)
	_step_pour(dt)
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
		return "Tipping cup %d into the mixing bin. Let go to stop." % (tipping + 1)
	if pouring >= 0:
		return "Scooping %s into cup %d. Watch the scale and let go when it reads right." % [mix.label(pouring).to_lower(), pour_cup + 1]
	var loaded := bed.filled() + bed.falling.size()
	if loaded < cfg.fill_cells() * cfg.min_fill_share:
		for c in cup_kind.size():
			if cup_cells[c] > 0:
				return "Drag cup %d onto the mixing bin to tip it in, or right click it to scoop a little back." % (c + 1)
		return "Hold left click on a supply and drag onto a cup to measure it. The recipe book has the proportions."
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
	lines.append("Hold left click on a supply and drag onto a measuring cup to scoop into it; the scale under the cup weighs it. A cup holds one ingredient at a time.")
	lines.append("Right click a cup to scoop a little back out. Its Dump back button pours it all back into the supply.")
	lines.append("Drag a cup onto the mixing bin to tip it in. The bin only goes back to the supply while it holds one ingredient%s." % (" (or transmute it apart, for mana)" if context.transmutation_known else ""))
	lines.append("Hold left click in the bin and move to stir. Fully mixed at %d%% evenness." % roundi(evenness_full * 100.0))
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

## Starts scooping ingredient `kind` from its supply into cup `cup` (-1: the cup already holding
## it, else the first empty one). Refused, with a message, when that cup holds another
## ingredient or is full.
func start_pour(kind: int, cup: int = -1) -> bool:
	if not accepting_input() or kind < 0 or kind >= mix.kinds():
		return false
	if cup < 0:
		cup = cup_for(kind)
	if cup < 0 or cup >= cup_kind.size():
		_warn("Both cups hold other ingredients. Tip one into the mixing bin or dump it back first.")
		return false
	if cup_kind[cup] >= 0 and cup_kind[cup] != kind:
		_warn("Cup %d holds %s. A measuring cup takes one ingredient: tip it into the bin or dump it back first." % [cup + 1, mix.label(cup_kind[cup]).to_lower()])
		stop_pour()
		return false
	if cup_cells[cup] >= cfg.cup_capacity_cells():
		_warn("Cup %d is full." % (cup + 1))
		stop_pour()
		return false
	if pouring != kind or pour_cup != cup:
		_pour_acc = 0.0
	pouring = kind
	pour_cup = cup
	stop_tip()
	stirring = false
	return true


func stop_pour() -> void:
	pouring = -1
	pour_cup = -1


## Starts tipping cup `cup` into the mixing bin, its grains falling at `column` (-1: under the
## cup's place on the bench). False, with a message, if the cup is empty.
func start_tip(cup: int, column: float = -1.0) -> bool:
	if not accepting_input() or cup < 0 or cup >= cup_kind.size():
		return false
	if cup_cells[cup] <= 0:
		_warn("Cup %d is empty. Drag an ingredient onto it from its supply first." % (cup + 1))
		return false
	stop_pour()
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
	stop_pour()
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
	stop_pour()
	stop_tip()
	stop_stir()
	if bed.filled() < cfg.fill_cells() * cfg.min_fill_share:
		_warn("Not enough in the mixing bin yet: fill it to the line first.")
		return false
	var err := ratio_error()
	var even := bed.evenness()
	add_note("Proportions: %s (target %s)." % [_shares_text(bed.settled_shares()), _shares_text(targets)])
	add_note("Mixing: %d%% even (fully mixed at %d%%)." % [roundi(even * 100.0), roundi(evenness_full * 100.0)])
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
	stop_pour()
	stop_tip()
	stop_stir()
	var fill := clampf(float(bed.filled()) / cfg.fill_cells(), 0.0, 1.0)
	var stage := "Loading" if fill < cfg.min_fill_share else "Mixing"
	suspend(stage, 0.5 * fill + 0.5 * mix_quality(), precision_now())


## Opens the recipe book. The minigame clock keeps running while it is open (a guess: reading
## the book is part of the work; the Guide is the pause).
func open_book() -> void:
	book_open = true
	_end_carry()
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
	if pour_cup == cup:
		stop_pour()


func _pay_mana(amount: float) -> void:
	if context.practice or amount <= 0.0 or context.stamina == null or context.stamina.vitals == null:
		return
	context.stamina.vitals.spend_mana(amount)
	result.mana_spent += amount


func _step_pour(dt: float) -> void:
	if pouring < 0 or pour_cup < 0:
		return
	# A scoop of heavy powder is manipulation too: half speed for Adamantite.
	_pour_acc += handling.scale_speed(cfg.pour_cells_per_second) * dt
	while _pour_acc >= 1.0:
		if cup_cells[pour_cup] >= cfg.cup_capacity_cells():
			_warn("Cup %d is full." % (pour_cup + 1))
			stop_pour()
			return
		if _load_cells_unpaid >= cfg.stamina_load_cells:
			if not spend_stamina_for(&"alloy_load"):
				_warn("Too tired to lift the scoop. Wait a moment for your stamina.")
				stop_pour()
				return
			_load_cells_unpaid -= cfg.stamina_load_cells
		_pour_acc -= 1.0
		_load_cells_unpaid += 1.0
		cup_kind[pour_cup] = pouring
		cup_cells[pour_cup] += 1
	if _sound_cooldown <= 0.0:
		play_sound(&"alloy_pour")
		_sound_cooldown = 0.25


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
		_update_carry(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var cup := cup_at(event.position)
		if cup >= 0:
			scoop_back(cup)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse = event.position
		set_hand(screen_to_bed(event.position))
		if event.pressed:
			if book_rect().has_point(event.position):
				open_book()
			elif supply_at(event.position) >= 0:
				_carry = {"what": &"supply", "index": supply_at(event.position)}
				_carry_over = ""
				_update_carry(event.position)
			elif cup_at(event.position) >= 0:
				var cup := cup_at(event.position)
				if cup_cells[cup] <= 0:
					_warn("Cup %d is empty. Drag an ingredient onto it from its supply first." % (cup + 1))
				else:
					_carry = {"what": &"cup", "index": cup}
					_carry_over = ""
					_update_carry(event.position)
			elif crucible_rect().grow(12.0).has_point(event.position):
				start_stir()
		else:
			_end_carry()
			stop_stir()
		accept_event()


## The mouse carries a scoop from a supply or a cup: act on what it is over.
func _update_carry(at: Vector2) -> void:
	if _carry.is_empty():
		return
	var over := ""
	var cup := cup_at(at)
	if cup >= 0 and _carry.what == &"supply":
		over = "cup%d" % cup
	elif crucible_rect().grow(12.0).has_point(at):
		over = "bin"
	if _carry.what == &"cup" and over == "bin" and tipping == _carry.index:
		set_tip_column(screen_to_bed(at).x)
	if over == _carry_over:
		return
	_carry_over = over
	if _carry.what == &"supply":
		if over.begins_with("cup"):
			start_pour(_carry.index, cup)
		else:
			stop_pour()
			if over == "bin":
				_warn("Measure it in a cup first, then tip the cup into the mixing bin.")
	else:
		if over == "bin":
			start_tip(_carry.index, screen_to_bed(at).x)
		else:
			stop_tip()


func _end_carry() -> void:
	_carry = {}
	_carry_over = ""
	stop_pour()
	stop_tip()


func _unhandled_input(event: InputEvent) -> void:
	if accepting_input() and not book_open and CraftMinigame.is_space_press(event):
		finish()
		get_viewport().set_input_as_handled()


# --- Layout -------------------------------------------------------------------------------------

func _work_area() -> Rect2:
	return Rect2(Vector2(0, 70), Vector2(maxf(size.x - PANEL_WIDTH - 20.0, 400.0), maxf(size.y - 90.0, 300.0)))


## Where the cups and the bin stand: the work area right of the supplies.
func _bench_area() -> Rect2:
	var area := _work_area()
	var left := SUPPLY_WIDTH + 30.0
	return Rect2(area.position + Vector2(left, 0), Vector2(area.size.x - left, area.size.y))


func cell_size() -> float:
	var bench := _bench_area()
	return minf(bench.size.x * 0.85 / cfg.bed_columns, bench.size.y * 0.52 / cfg.bed_rows)


func crucible_rect() -> Rect2:
	var bench := _bench_area()
	var cs := cell_size()
	var w := cs * cfg.bed_columns
	var h := cs * cfg.bed_rows
	return Rect2(Vector2(bench.position.x + (bench.size.x - w) * 0.5, bench.end.y - h - 20.0), Vector2(w, h))


## The supply of ingredient `kind`: down the left of the bench.
func supply_rect(kind: int) -> Rect2:
	var area := _work_area()
	var h := minf(84.0, (area.size.y - 140.0) / maxf(mix.kinds(), 1.0) - 14.0)
	return Rect2(area.position + Vector2(14.0, 14.0 + kind * (h + 14.0)), Vector2(SUPPLY_WIDTH, h))


func supply_at(at: Vector2) -> int:
	for k in mix.kinds():
		if supply_rect(k).grow(6.0).has_point(at):
			return k
	return -1


## Space above the bin the cups and their scales stand in.
func _cup_zone() -> Rect2:
	var bench := _bench_area()
	var cr := crucible_rect()
	return Rect2(Vector2(cr.position.x, bench.position.y), Vector2(cr.size.x, cr.position.y - bench.position.y - 14.0))


## The body of measuring cup `cup` (on its scale, above the bin).
func cup_rect(cup: int) -> Rect2:
	var zone := _cup_zone()
	var h := clampf(zone.size.y - 90.0, 50.0, 170.0)
	var w := clampf(h * 0.9, 60.0, 150.0)
	var x := crucible_rect().position.x + cup_column(cup) * cell_size()
	return Rect2(Vector2(x - w * 0.5, zone.position.y + 26.0), Vector2(w, h))


## The scale cup `cup` stands on, with its readout.
func scale_rect(cup: int) -> Rect2:
	var r := cup_rect(cup)
	return Rect2(Vector2(r.position.x - 20.0, r.end.y + 2.0), Vector2(r.size.x + 40.0, 46.0))


func cup_at(at: Vector2) -> int:
	for c in cup_kind.size():
		if cup_rect(c).grow(8.0).has_point(at):
			return c
	return -1


## The little recipe book lying on the bench, bottom left.
func book_rect() -> Rect2:
	var area := _work_area()
	return Rect2(Vector2(area.position.x + 30.0, area.end.y - 96.0), Vector2(104.0, 76.0))


## The open book, over the bench.
func book_open_rect() -> Rect2:
	var w := minf(size.x - 80.0, 1100.0)
	var h := minf(size.y - 70.0, 600.0)
	return Rect2((size - Vector2(w, h)) * 0.5 - Vector2(0, 14), Vector2(w, h))


func _book_arrow_rect(dir: int) -> Rect2:
	var r := book_open_rect()
	var x := r.position.x + 18.0 if dir < 0 else r.end.x - 58.0
	return Rect2(Vector2(x, r.end.y - 50.0), Vector2(40.0, 32.0))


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


# --- Drawing (placeholder art) ------------------------------------------------------------------

func _draw() -> void:
	if bed == null:
		return
	var font := MinigameArt.font()
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), Color(0.09, 0.08, 0.1))
	draw_string(font, Vector2(18, 26), message, HORIZONTAL_ALIGNMENT_LEFT, size.x - PANEL_WIDTH - 30, 17, Color(0.95, 0.92, 0.85))
	draw_string(font, Vector2(18, 48), "%s alloy: drag from a supply onto a cup, drag a cup onto the bin, hold in the bin to stir, Space to tip it out." % mix.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PANEL_WIDTH - 30, 13, Color(0.7, 0.72, 0.78))
	for k in mix.kinds():
		_draw_supply(k, font)
	_draw_crucible(font)
	for c in cup_kind.size():
		_draw_scale(c, font)
		if c != tipping and not (_carry.get("what") == &"cup" and _carry.get("index") == c):
			_draw_cup(c, cup_rect(c), 0.0, font)
	_draw_falling()
	_draw_carried(font)
	_draw_paddle()
	_draw_book_closed(font)
	_draw_panel(font)
	if book_open:
		_draw_book_open(font)


func _draw_supply(k: int, font: Font) -> void:
	var r := supply_rect(k)
	var col := mix.colour(k)
	var lit := pouring == k
	# A wooden supply tub heaped with the ingredient (placeholder).
	draw_rect(r, Color(0.22, 0.18, 0.15))
	draw_rect(Rect2(r.position + Vector2(8, 26), r.size - Vector2(16, 34)), col.darkened(0.1))
	for i in 11:
		var px := r.position.x + 14.0 + fmod(float(i) * 37.0, r.size.x - 28.0)
		draw_circle(Vector2(px, r.position.y + 30.0 + float(i % 3) * 5.0), 5.0, col.lightened(0.08 * (i % 2)))
	draw_rect(r, Color(1, 0.85, 0.45) if lit else Color(0.5, 0.42, 0.34), false, 3.0 if lit else 2.0)
	draw_string(font, r.position + Vector2(6, 18), mix.label(k), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 14, Color(0.95, 0.92, 0.85))
	draw_string(font, Vector2(r.position.x + 6, r.end.y - 6), "supply", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 11, Color(0.85, 0.8, 0.7, 0.8))


## A measuring cup (placeholder): a tapered tin cup with tick marks, filled to its contents.
## `tilt` in radians turns it about its centre (tipping into the bin).
func _draw_cup(c: int, r: Rect2, tilt: float, font: Font) -> void:
	var centre := r.get_center()
	draw_set_transform_matrix(Transform2D(tilt, centre))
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
	var lit := pour_cup == c or tipping == c
	draw_polyline(body, Color(1, 0.85, 0.45) if lit else Color(0.78, 0.8, 0.86), 3.0 if lit else 2.0)
	# Handle and pouring lip.
	draw_arc(Vector2(hw + 6, -hh * 0.15), hh * 0.36, -PI * 0.5, PI * 0.5, 12, Color(0.78, 0.8, 0.86), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-hw, -hh), Vector2(-hw - 12, -hh - 8), Vector2(-hw + 6, -hh)]), Color(0.78, 0.8, 0.86))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if tilt == 0.0:
		var name := mix.label(cup_kind[c]) if cup_cells[c] > 0 and cup_kind[c] >= 0 else "empty"
		draw_string(font, Vector2(r.position.x - 40, r.position.y - 10), "Cup %d · %s" % [c + 1, name], HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80, 15, Color(0.92, 0.9, 0.84))


## The scale under a cup with its live weight readout.
func _draw_scale(c: int, font: Font) -> void:
	var s := scale_rect(c)
	draw_rect(Rect2(s.position, Vector2(s.size.x, 8)), Color(0.55, 0.5, 0.42))
	draw_rect(Rect2(s.position + Vector2(10, 8), Vector2(s.size.x - 20, s.size.y - 8)), Color(0.25, 0.22, 0.2))
	var screen := Rect2(s.position + Vector2(18, 13), Vector2(s.size.x - 36, s.size.y - 18))
	draw_rect(screen, Color(0.08, 0.12, 0.08))
	draw_string(font, Vector2(screen.position.x, screen.position.y + screen.size.y - 6), grams_text(cup_cells[c]), HORIZONTAL_ALIGNMENT_CENTER, screen.size.x, 20, Color(0.55, 1.0, 0.55))


## What the mouse (or a scripted player) carries: a scoop from a supply pouring into a cup, or a
## cup tipped over the bin.
func _draw_carried(font: Font) -> void:
	if pouring >= 0 and pour_cup >= 0:
		var r := cup_rect(pour_cup)
		var col := mix.colour(pouring)
		var lip := Vector2(r.get_center().x + 6, r.position.y - 30)
		draw_colored_polygon(PackedVector2Array([lip + Vector2(-22, -10), lip + Vector2(14, -16), lip + Vector2(18, 4), lip + Vector2(-16, 8)]), Color(0.55, 0.5, 0.44))
		draw_line(lip + Vector2(16, -6), lip + Vector2(58, -30), Color(0.45, 0.36, 0.26), 5.0)
		var surface := r.end.y - clampf(float(cup_cells[pour_cup]) / cfg.cup_capacity_cells(), 0.0, 1.0) * r.size.y
		for i in 7:
			var y := lerpf(lip.y + 6.0, surface, fmod(elapsed() * 3.0 + i / 7.0, 1.0))
			draw_rect(Rect2(Vector2(lip.x - 8 + (i % 3) * 5, y), Vector2(4, 4)), col.lightened(0.15))
	var cup := tipping
	var tilt := -1.1
	var at := Vector2.ZERO
	if cup >= 0:
		var cr := crucible_rect()
		at = Vector2(bed_to_screen(Vector2(tip_column, 0)).x + cup_rect(cup).size.x * 0.55, cr.position.y - cup_rect(cup).size.y * 0.35)
	elif _carry.get("what") == &"cup":
		cup = _carry.index
		tilt = 0.0
		at = _mouse
	if cup < 0:
		return
	var r := cup_rect(cup)
	_draw_cup(cup, Rect2(at - r.size * 0.5, r.size), tilt, font)


func _draw_crucible(font: Font) -> void:
	var cr := crucible_rect()
	var cs := cell_size()
	draw_rect(cr.grow(6.0), Color(0.3, 0.28, 0.3))
	draw_rect(cr, Color(0.13, 0.12, 0.13))
	for c in bed.cols:
		for r in bed.heights[c]:
			var s := bed.cell(c, r)
			var colour := Color(0, 0, 0)
			for k in mix.kinds():
				colour += mix.colour(k) * s[k]
			colour.a = 1.0
			var speckle := 0.9 + 0.1 * float(((c * 73 + r * 151) % 17)) / 16.0
			colour = Color(colour.r * speckle, colour.g * speckle, colour.b * speckle)
			draw_rect(Rect2(cr.position.x + c * cs, cr.end.y - (r + 1) * cs, cs + 0.5, cs + 0.5), colour)
	var fy := cr.end.y - cfg.fill_rows * cs
	var x := cr.position.x
	while x < cr.end.x:
		draw_line(Vector2(x, fy), Vector2(minf(x + 10.0, cr.end.x), fy), Color(1, 0.85, 0.45, 0.8), 2.0)
		x += 18.0
	draw_string(font, Vector2(cr.end.x + 10, fy + 5), "fill line", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.85, 0.45, 0.8))
	draw_string(font, Vector2(cr.end.x + 10, cr.end.y - 26), "Mixing bin", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.9, 0.84))
	draw_string(font, Vector2(cr.end.x + 10, cr.end.y - 8), grams_text(bed.filled()), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 1.0, 0.55))


func _draw_falling() -> void:
	var cs := cell_size()
	for g in bed.falling:
		var col := clampi(int(g.x), 0, bed.cols - 1)
		var top := bed_to_screen(Vector2(g.x, g.y0)).y
		var land := bed_to_screen(Vector2(g.x, bed.heights[col])).y
		var y := lerpf(top, land, clampf(g.t / maxf(cfg.fall_seconds, 0.001), 0.0, 1.0))
		draw_rect(Rect2(bed_to_screen(Vector2(g.x, 0)).x - cs * 0.3, y, cs * 0.6, cs * 0.6), mix.colour(g.kind).lightened(0.15))


func _draw_paddle() -> void:
	var p := bed_to_screen(paddle)
	var rad := cfg.paddle_radius * cell_size()
	var colour := Color(0.72, 0.58, 0.38) if stirring else Color(0.72, 0.58, 0.38, 0.45)
	draw_line(p, p + Vector2(18, -crucible_rect().size.y * 0.7), colour.darkened(0.2), 6.0)
	draw_arc(p, rad, 0.0, TAU, 32, colour, 3.0 if stirring else 2.0)


## The closed recipe book on the bench (placeholder: a small leather book with a clasp).
func _draw_book_closed(font: Font) -> void:
	var r := book_rect()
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
	var y := area.position.y + 24.0
	draw_string(font, Vector2(area.position.x, y), e.name, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 30, ink)
	y += 30.0
	draw_string(font, Vector2(area.position.x, y), "By weight, %: " + " : ".join(e.ingredients), HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 17, faint)
	y += 38.0
	var label_w := minf(120.0, area.size.x * 0.27)
	var grades: Array = e.grades
	var col_w := (area.size.x - label_w) / maxf(grades.size(), 1.0)
	for j in grades.size():
		draw_string(font, Vector2(area.position.x + label_w + j * col_w, y), "Grade " + CraftGrade.letter(grades[j]), HORIZONTAL_ALIGNMENT_CENTER, col_w, 17, ink)
	y += 8.0
	draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), faint, 1.0)
	var row_h := clampf((area.end.y - y - 36.0) / maxf(e.rows.size(), 1.0), 22.0, 58.0)
	for row: Dictionary in e.rows:
		y += row_h
		draw_string(font, Vector2(area.position.x, y - 10), row.label, HORIZONTAL_ALIGNMENT_LEFT, label_w, 18, ink)
		var cells: Array = row.cells
		for j in cells.size():
			draw_string(font, Vector2(area.position.x + label_w + j * col_w, y - 10), cells[j], HORIZONTAL_ALIGNMENT_CENTER, col_w, 18, faint if row.blank else ink)
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(faint, 0.4), 1.0)
	draw_string(font, Vector2(area.position.x, area.end.y - 4), "%s  not decided yet" % BLANK, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 15, faint)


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
