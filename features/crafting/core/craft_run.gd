class_name CraftRun
extends RefCounted
## One crafting run: the chain of steps from what Rascal holds to the finished item, and the
## rules for getting through it (BLACKSMITHING_DESIGN.md section 4).
##
## Each pending step is finished by one of three interchangeable resolvers:
##   manual     begin_manual() hands back a minigame context; finish_manual(result) scores it
##   repeat     repeat(record) replays a stored record instantly
##   transmute  transmute() skips the step with perfect speed and accuracy, for real mana
## Automatic steps (assembly) use run_automatic().
##
## The grade of a step is the grade its play earned, limited by the worst graded input it
## consumed. Tool and station grades are never part of that sum.

signal step_started(entry: CraftChainEntry, how: StringName)
signal step_resolved(review: CraftStepReview)
signal finished(outcome: StringName)
## The step in play was put down part-way and kept as unfinished work.
signal suspended(workpiece: CraftWorkpiece)

enum State { READY, PLAYING, FINISHED }

const HOW_MANUAL := &"manual"
const HOW_REPEAT := &"repeat"
const HOW_TRANSMUTE := &"transmute"
const HOW_AUTOMATIC := &"automatic"
## The grade an automatic step takes when none of its inputs carry a grade.
const UNGRADED_AUTOMATIC_GRADE := CraftGrade.B
const MAX_PLAN_DEPTH := 4

var session: CraftSession
var recipe: CraftRecipe
## Every chip of the step bar, in order.
var entries: Array[CraftChainEntry] = []
## Index of the step to do next (-1 once the run is over).
var index: int = -1
var state: State = State.READY
## &"completed", &"failed", &"stopped" or &"suspended" (work put down part-way) once finished.
var outcome: StringName = &""
## True while the last step left nothing storable (molten metal): the next step must follow.
var carry_active: bool = false
var carry_grade: int = CraftGrade.NONE
## The finished item and its grade, once completed.
var result_item: StringName = &""
var result_grade: int = CraftGrade.NONE
## Why the last begin/repeat/transmute call was refused, in plain words.
var last_error: String = ""
## Reviews of the steps resolved in this run, in order.
var reviews: Array[CraftStepReview] = []

## Which of several grades of the same input to use. False (the default, INVENTORY_DESIGN.md):
## the lowest grade that will do, so better stock is kept for when it matters. True: the best
## held, for the best possible result. Repeats always use the lowest grade their record allows.
var use_best_inputs: bool = false:
	set(v):
		if v != use_best_inputs:
			use_best_inputs = v
			_refresh_held()

## "Up to 99 at once" (Stalker, December 16): how many more copies to make from records once this
## run (played by hand) completes. finish_batch() makes them and zeroes this.
var batch_more: int = 0
## Copies asked for in all (this one plus batch_more), kept after finish_batch() for the summary.
var batch_total: int = 1
## Copies finish_batch() made after this one, and why it stopped short ("" when it did not).
var batch_made: int = 0
var batch_error: String = ""

var _open: Dictionary = {}
## Unfinished work this run picks up (null for a fresh run). Its step is resumed without
## consuming inputs again; the steps before it count as already done.
var resume_workpiece: CraftWorkpiece
## The workpiece that suspend put down in this run, if any.
var suspended_workpiece: CraftWorkpiece


func _init(p_session: CraftSession, p_recipe: CraftRecipe, p_resume: CraftWorkpiece = null) -> void:
	session = p_session
	recipe = p_recipe
	resume_workpiece = p_resume
	var forced := recipe.step_index(p_resume.step_id) if p_resume != null else -1
	_plan(recipe, 0, forced)
	index = _next_pending(0)


## True if the current step resumes unfinished work.
func resuming_current() -> bool:
	var e := current()
	return resume_workpiece != null and e != null and e.recipe == recipe and e.step.id == resume_workpiece.step_id

## True if the current step could use more than one grade of some input, so the choice between
## the lowest that will do and the best held matters.
func has_input_choice() -> bool:
	var e := current()
	if state != State.READY or e == null:
		return false
	for item_id: StringName in e.step.inputs:
		if not CraftItems.is_graded(item_id):
			continue
		var need: int = e.step.inputs[item_id]
		if session.store.preview_take(item_id, need, true).lowest_grade != session.store.preview_take(item_id, need, false).lowest_grade:
			return true
	return false


# --- Reading the run --------------------------------------------------------------------------

func current() -> CraftChainEntry:
	return entries[index] if index >= 0 and index < entries.size() else null


func is_finished() -> bool:
	return state == State.FINISHED


## True if the run may be stopped now without losing anything.
func can_stop() -> bool:
	return state == State.READY and not carry_active


## Raw and bought materials still missing for the whole run, as plain lines ("4 more Iron ore").
## Things made along the way are taken into account. Empty when the run can go all the way.
func missing_materials() -> Array[String]:
	var made := {}
	var needs := {}
	var subs := {}
	for i in range(maxi(index, 0), entries.size()):
		var e := entries[i]
		if e.status != CraftChainEntry.Status.PENDING:
			continue
		for item_id: StringName in e.step.inputs:
			var qty: int = e.step.inputs[item_id]
			var from_made := mini(made.get(item_id, 0), qty)
			made[item_id] = made.get(item_id, 0) - from_made
			if qty - from_made > 0:
				needs[item_id] = needs.get(item_id, 0) + qty - from_made
				if e.step.input_substitutes.has(item_id):
					subs[item_id] = e.step.input_substitutes[item_id]
		if e.step.has_storable_output():
			made[e.step.output_item] = made.get(e.step.output_item, 0) + e.step.output_quantity
	var out: Array[String] = []
	for item_id: StringName in needs:
		var have := session.store.count(item_id)
		if subs.has(item_id):
			have += session.store.count(subs[item_id]) * maxi(session.rules.grades.scrap_as_ore, 1)
		if have < needs[item_id]:
			out.append("%d more %s" % [needs[item_id] - have, CraftItems.base_name(item_id)])
	return out


## What the current step still lacks of its own inputs, as plain lines. Empty when it has them.
func current_step_missing() -> Array[String]:
	var e := current()
	if state != State.READY or e == null:
		return []
	var out: Array[String] = []
	out.assign(_prepare(e, use_best_inputs, CraftGrade.NONE).missing)
	return out


## The best grade step `i` can still end with, and why: {"grade", "reason"}. Only inputs limit
## a step; tools and stations never do.
func best_possible(i: int) -> Dictionary:
	var made := {}
	var prev_cap := carry_grade if carry_active else CraftGrade.NONE
	var prev_name := _previous_step_name(index)
	var prev_carries := carry_active
	var answer := {"grade": CraftGrade.S, "reason": ""}
	for j in range(maxi(index, 0), mini(i, entries.size() - 1) + 1):
		var e := entries[j]
		if e.status != CraftChainEntry.Status.PENDING and e.status != CraftChainEntry.Status.ACTIVE:
			continue
		var cap := CraftGrade.S
		var reason := ""
		if prev_carries and prev_cap != CraftGrade.NONE and prev_cap < cap:
			cap = prev_cap
			reason = "The %s before it is grade %s." % [prev_name.to_lower(), CraftGrade.letter(prev_cap)]
		for item_id: StringName in e.step.inputs:
			if not CraftItems.is_graded(item_id):
				continue
			var g := CraftGrade.NONE
			var plan := session.store.preview_take(item_id, e.step.inputs[item_id], use_best_inputs)
			if plan.ok:
				g = plan.lowest_grade
			elif made.has(item_id):
				g = made[item_id]
			if g != CraftGrade.NONE and g < cap:
				cap = g
				reason = "Grade %s %s." % [CraftGrade.letter(g), CraftItems.base_name(item_id).to_lower()]
		if e.step.has_storable_output():
			made[e.step.output_item] = cap
		prev_cap = cap
		prev_name = e.step.display_name
		prev_carries = not e.step.has_storable_output()
		answer = {"grade": cap, "reason": reason}
	return answer


# --- Resolver 1: play it ----------------------------------------------------------------------

## Whether the current step can be played by hand now: {"ok", "reason"}.
func manual_option() -> Dictionary:
	var e := current()
	if state != State.READY or e == null:
		return {"ok": false, "reason": "No step is waiting."}
	if e.step.automatic:
		return {"ok": false, "reason": "This step needs no play."}
	var missing: Array[String] = []
	CraftImplements.for_step(session.rules, session.workshop, session.inventory, e.step, missing, session.rules.materials.find(e.recipe.material))
	if not missing.is_empty():
		return {"ok": false, "reason": " ".join(missing)}
	if resuming_current():
		return {"ok": true, "reason": ""}
	var prep := _prepare(e, use_best_inputs, CraftGrade.NONE)
	if not prep.missing.is_empty():
		return {"ok": false, "reason": "Missing: %s." % ", ".join(prep.missing)}
	if not session.vitals.can_work(session.work_units(e.step)):
		return {"ok": false, "reason": "Too hungry and thirsty to work, with too little mana to make up for it."}
	return {"ok": true, "reason": ""}


## Starts the current step by hand: consumes its inputs, charges its work units and returns the
## context for its minigame. Returns null (see last_error) if it cannot start.
func begin_manual() -> CraftMinigameContext:
	var option := manual_option()
	if not option.ok:
		last_error = option.reason
		return null
	var e := current()
	var prep: Dictionary
	var units: float
	var w: CraftWorkpiece = resume_workpiece if resuming_current() else null
	if w != null:
		# Resuming: the inputs and work units were paid when the step first began.
		prep = {"missing": [] as Array[String], "takes": [] as Array[Dictionary], "inputs": w.inputs.duplicate(true), "cap": w.input_cap, "cap_reason": w.cap_reason}
		units = 0.0
	else:
		prep = _prepare(e, use_best_inputs, CraftGrade.NONE)
		units = session.work_units(e.step)
		_consume(prep)
		session.vitals.try_spend_work(units)
	var ctx := session.build_context(e.recipe, e.step, prep.inputs, prep.cap, false)
	ctx.workpiece = w
	_open = {"entry": e, "prep": prep, "units": units, "implements": ctx.implements, "workpiece": w}
	e.status = CraftChainEntry.Status.ACTIVE
	state = State.PLAYING
	step_started.emit(e, HOW_MANUAL)
	Events.craft_step_started.emit(e.recipe.id, e.step.id, e.step.operation, HOW_MANUAL)
	return ctx


## Scores a finished minigame and closes the step. Returns its quality review.
func finish_manual(result: CraftMinigameResult) -> CraftStepReview:
	if state != State.PLAYING:
		return null
	var e: CraftChainEntry = _open.entry
	var prep: Dictionary = _open.prep
	var grades := session.rules.grades
	var w: CraftWorkpiece = _open.get("workpiece")
	if result.suspended and not result.failed:
		_suspend(e, prep, result, w)
		return null
	if w != null:
		# Finishing resumed work: count what earlier sittings paid, once.
		result.stamina_spent += w.stamina_spent
		result.mana_spent += w.mana_spent
		for item_id in w.consumables:
			result.consumables[item_id] = result.consumables.get(item_id, 0) + w.consumables[item_id]
		for m in w.mistakes:
			result.notes.append(m)
		_open.units = w.work_units
		if session.workshop != null:
			session.workshop.remove_workpiece(w)
		resume_workpiece = null
	var review := _new_review(e, HOW_MANUAL, prep)
	review.speed_score = result.speed_score
	review.precision_score = result.precision_score
	review.score = grades.score(result.speed_score, result.precision_score, result.speed_weight, result.precision_weight)
	review.mana = result.mana_spent
	review.stamina = result.stamina_spent
	review.work_units = _open.units
	review.consumables = result.consumables.duplicate()
	review.seconds = result.seconds
	review.notes = result.notes.duplicate()
	for imp: CraftImplement in _open.implements.values():
		if not imp.missing:
			review.implements_used.append(imp.describe())
	var failed := result.failed
	if not failed and result.seconds > grades.timeout_for(e.step.par_seconds) + 0.001:
		failed = true
		result.fail_reason = &"timeout"
		result.fail_text = "It took too long."
	if failed:
		review.earned_grade = CraftGrade.F
		review.fail_reason = result.fail_reason
		review.fail_text = result.fail_text
	else:
		review.earned_grade = grades.grade_for_result(result, review.score)
		if review.earned_grade == CraftGrade.F:
			review.fail_text = "The work was too rough to use."
	_apply_cap(review, review.earned_grade)
	if review.passed():
		review.xp_gained = session.progress.award_manual(session.rules, session.catalog, e.recipe, e.step, review.grade)
		var record := _record_from(review, e, prep)
		for role: StringName in _open.implements:
			var imp: CraftImplement = _open.implements[role]
			if not imp.missing:
				record.equipment[role] = {"name": imp.display_name, "grade": imp.grade, "label": imp.grade_label}
		review.new_record = session.progress.add_record(session.rules.records_xp, record)
		if review.new_record:
			Events.craft_record_set.emit(e.recipe.id, e.step.id, review.grade, HOW_MANUAL)
	_close(e, review)
	return review


## Gives up the step being played (or the charge waiting for its next step): an F.
func abandon() -> CraftStepReview:
	if state == State.PLAYING:
		var r := CraftMinigameResult.new()
		r.failed = true
		r.fail_reason = &"abandoned"
		r.fail_text = "The work was abandoned."
		return finish_manual(r)
	if state == State.READY and carry_active:
		var e := current()
		var review := _new_review(e, HOW_MANUAL, {"inputs": [] as Array[Dictionary], "cap": carry_grade, "cap_reason": ""})
		review.earned_grade = CraftGrade.F
		review.grade = CraftGrade.F
		review.fail_reason = &"abandoned"
		review.fail_text = "The charge was left to go cold."
		_close(e, review)
		return review
	stop()
	return null


# --- Resolver 2: repeat a record --------------------------------------------------------------

## Every record that could repeat the current step, best first, each with whether it can be
## used right now: [{"record": CraftRecord, "ok": bool, "reason": String}]. The transmuted
## record, if there is one, comes last.
func repeat_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var e := current()
	if state != State.READY or e == null or e.step.automatic:
		return out
	var list := session.progress.records_for(e.recipe.id, e.step.id)
	var t := session.progress.transmute_record(e.recipe.id, e.step.id)
	if t != null:
		list.append(t)
	for record in list:
		var check := repeat_check(record)
		out.append({"record": record, "ok": check.ok, "reason": check.reason})
	return out


## Whether `record` can repeat the current step now: {"ok", "reason"}.
func repeat_check(record: CraftRecord) -> Dictionary:
	var e := current()
	if state != State.READY or e == null:
		return _no("No step is waiting.")
	if record.recipe_id != e.recipe.id or record.step_id != e.step.id:
		return _no("That record is for another step.")
	var rules := session.rules
	if record.transmuted:
		if not session.progress.knows_transmutation(e.step.operation):
			return _no("Rascal has not learned this transmutation.")
	else:
		var missing: Array[String] = []
		var imps := CraftImplements.for_step(rules, session.workshop, session.inventory, e.step, missing)
		if not missing.is_empty():
			return _no(" ".join(missing))
		if rules.records_xp.repeat_needs_equal_or_better_equipment:
			for role: StringName in record.equipment:
				var was: Dictionary = record.equipment[role]
				var now: CraftImplement = imps.get(role)
				# Tools (and fitted parts) all work at one quality for now (Dec 17), so only having
				# one counts; stations still have to be as good.
				var is_tool := now != null and (now.kind == CraftImplement.Kind.TOOL or now.item_id != &"")
				if now == null or now.missing or (not is_tool and now.grade < was.grade):
					return _no("The %s is worse than the one this record was set with (%s)." % [String(was.name).to_lower(), was.label])
	if carry_active and record.input_grade != CraftGrade.NONE and carry_grade < record.input_grade:
		return _no("The %s before it was grade %s; this record needs grade %s." % [
			_previous_step_name(index).to_lower(), CraftGrade.letter(carry_grade), CraftGrade.letter(record.input_grade)])
	var prep := _prepare(e, false, record.input_grade)
	if not prep.missing.is_empty():
		return _no("Missing: %s." % ", ".join(prep.missing))
	for item_id: StringName in record.consumables:
		var need: int = record.consumables[item_id] + e.step.inputs.get(item_id, 0)
		if session.store.count(item_id) < need:
			return _no("Missing: %d more %s." % [need - session.store.count(item_id), CraftItems.base_name(item_id)])
	var mana_needed: float = record.mana + session.stamina.cost(_net_stamina(record)).from_mana
	if not record.transmuted:
		if not session.vitals.can_work(record.work_units):
			return _no("Too hungry and thirsty to work, with too little mana to make up for it.")
		mana_needed += session.vitals.work_mana_cost(record.work_units)
	if mana_needed > session.vitals.mana() + 0.0001:
		return _no("Not enough mana (needs %d)." % ceili(mana_needed))
	return {"ok": true, "reason": ""}


## The best record that can repeat the current step now (null if none can).
func best_usable_record() -> CraftRecord:
	for option in repeat_options():
		if option.ok:
			return option.record
	return null


## Repeats a record: instantly produces its grade and charges its costs. No XP, and records are
## left untouched. Returns the review, or null (see last_error) if the record cannot be used.
func repeat(record: CraftRecord) -> CraftStepReview:
	var check := repeat_check(record)
	if not check.ok:
		last_error = check.reason
		return null
	var e := current()
	var prep := _prepare(e, false, record.input_grade)
	_consume(prep)
	for item_id: StringName in record.consumables:
		session.store.take(item_id, record.consumables[item_id])
	if not record.transmuted:
		session.vitals.try_spend_work(record.work_units)
	# Recorded time credits the stamina that would have regenerated over it.
	var net := _net_stamina(record)
	if net > 0.0:
		session.stamina.spend(net)
	else:
		session.stamina.regen(-net / maxf(session.rules.stamina.working_stamina_regen_per_second, 0.0001))
	session.vitals.spend_mana(minf(record.mana, session.vitals.mana()))
	step_started.emit(e, HOW_REPEAT)
	Events.craft_step_started.emit(e.recipe.id, e.step.id, e.step.operation, HOW_REPEAT)
	var review := _new_review(e, HOW_REPEAT, prep)
	review.mana = record.mana
	review.stamina = record.stamina
	review.work_units = 0.0 if record.transmuted else record.work_units
	review.consumables = record.consumables.duplicate()
	review.seconds = record.seconds
	for role: StringName in record.equipment:
		review.implements_used.append("%s (%s)" % [record.equipment[role].name, record.equipment[role].label])
	review.earned_grade = record.grade
	_apply_cap(review, record.grade)
	_close(e, review)
	return review


## True if every remaining step can be repeated from records in one go.
func can_repeat_all() -> bool:
	if state != State.READY:
		return false
	for i in range(index, entries.size()):
		var e := entries[i]
		if e.status != CraftChainEntry.Status.PENDING or e.step.automatic:
			continue
		if i == index:
			if _pick_repeat_record() == null:
				return false
		elif session.progress.records_for(e.recipe.id, e.step.id).is_empty() \
				and session.progress.transmute_record(e.recipe.id, e.step.id) == null:
			return false
	return true


## Repeats every remaining step from records, as far as it can go. Returns the reviews. It only
## starts a step that leaves nothing storable if the step after it can be repeated too.
func repeat_all() -> Array[CraftStepReview]:
	var out: Array[CraftStepReview] = []
	while state == State.READY:
		var e := current()
		var review: CraftStepReview = null
		if e.step.automatic:
			review = run_automatic()
		else:
			var record := _pick_repeat_record()
			if record != null:
				review = repeat(record)
		if review == null:
			break
		out.append(review)
	return out


# --- Resolver 3: transmute it -----------------------------------------------------------------

## The transmutation choice for the current step: {"visible", "ok", "reason", "mana"}. Hidden
## until Rascal has learned the matching ability.
func transmute_option() -> Dictionary:
	var e := current()
	var out := {"visible": false, "ok": false, "reason": "", "mana": 0.0}
	if state != State.READY or e == null or e.step.automatic:
		return out
	if not session.progress.knows_transmutation(e.step.operation):
		return out
	out.visible = true
	out.mana = session.work_units(e.step) * session.rules.transmutation.transmute_mana_per_work_unit
	var prep := _prepare(e, use_best_inputs, CraftGrade.NONE)
	if not prep.missing.is_empty():
		out.reason = "Missing: %s." % ", ".join(prep.missing)
	elif out.mana > session.vitals.mana() + 0.0001:
		out.reason = "Not enough mana (needs %d)." % ceili(out.mana)
	else:
		out.ok = true
	return out


## Skips the current step with perfect speed and accuracy. Needs no tools and no station; costs
## real mana; pays no XP; stores its own record. It cannot beat a lower-grade input.
func transmute() -> CraftStepReview:
	var option := transmute_option()
	if not option.ok:
		last_error = option.reason if option.visible else "Rascal has not learned this transmutation."
		return null
	var e := current()
	var prep := _prepare(e, use_best_inputs, CraftGrade.NONE)
	_consume(prep)
	session.vitals.spend_mana(option.mana)
	step_started.emit(e, HOW_TRANSMUTE)
	Events.craft_step_started.emit(e.recipe.id, e.step.id, e.step.operation, HOW_TRANSMUTE)
	var review := _new_review(e, HOW_TRANSMUTE, prep)
	review.speed_score = 1.0
	review.precision_score = 1.0
	review.score = 100.0
	review.mana = option.mana
	review.earned_grade = CraftGrade.S
	_apply_cap(review, CraftGrade.S)
	var record := _record_from(review, e, prep)
	record.transmuted = true
	review.new_record = session.progress.add_record(session.rules.records_xp, record)
	Events.craft_record_set.emit(e.recipe.id, e.step.id, review.grade, HOW_TRANSMUTE)
	_close(e, review)
	return review


# --- Automatic steps --------------------------------------------------------------------------

## Whether the current automatic step (assembly) can run now: {"ok", "reason"}.
func automatic_option() -> Dictionary:
	var e := current()
	if state != State.READY or e == null or not e.step.automatic:
		return _no("No automatic step is waiting.")
	if e.step.station != &"" and (session.workshop == null or session.workshop.station(e.step.station) == null):
		return _no("Needs a %s." % String(e.step.station).replace("_", " "))
	var prep := _prepare(e, use_best_inputs, CraftGrade.NONE)
	if not prep.missing.is_empty():
		return _no("Missing: %s." % ", ".join(prep.missing))
	if not session.vitals.can_work(session.work_units(e.step)):
		return _no("Too hungry and thirsty to work, with too little mana to make up for it.")
	return {"ok": true, "reason": ""}


## Runs an automatic step (assembly): the result takes the grade of its inputs.
func run_automatic() -> CraftStepReview:
	var option := automatic_option()
	if not option.ok:
		last_error = option.reason
		return null
	var e := current()
	var prep := _prepare(e, use_best_inputs, CraftGrade.NONE)
	var units := session.work_units(e.step)
	_consume(prep)
	session.vitals.try_spend_work(units)
	step_started.emit(e, HOW_AUTOMATIC)
	Events.craft_step_started.emit(e.recipe.id, e.step.id, e.step.operation, HOW_AUTOMATIC)
	var review := _new_review(e, HOW_AUTOMATIC, prep)
	review.work_units = units
	review.earned_grade = prep.cap if prep.cap != CraftGrade.NONE else UNGRADED_AUTOMATIC_GRADE
	review.grade = review.earned_grade
	_close(e, review)
	return review


# --- Stopping ---------------------------------------------------------------------------------

## Stops at a safe point. What has been made so far stays in the inventory.
## Makes the rest of an "up to 99" batch from the records this run just left. Only after the run
## completed; does nothing (and returns {}) otherwise or when no batch was asked for. Returns
## CraftSession.make_from_records's answer.
func finish_batch() -> Dictionary:
	if batch_more <= 0 or outcome != &"completed":
		return {}
	var more := batch_more
	batch_total = 1 + more
	batch_more = 0
	var res := session.make_from_records(recipe.id, more)
	batch_made = res.made
	batch_error = res.error
	return res


func stop() -> void:
	if can_stop():
		_finish(&"stopped")


# --- Internals --------------------------------------------------------------------------------

static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


## Builds the chain for `p_recipe`: the recipes that make its missing inputs first, then its own
## steps. Steps whose result Rascal already holds are marked HELD.
func _plan(p_recipe: CraftRecipe, depth: int, forced_start: int = -1) -> void:
	var steps := p_recipe.steps
	var start := 0
	var held_grade := CraftGrade.NONE
	if forced_start >= 0:
		# Resuming unfinished work: everything before its step is already in the workpiece.
		start = forced_start
		held_grade = resume_workpiece.input_cap if resume_workpiece != null else CraftGrade.NONE
	for k in range(steps.size() - 1, 0, -1):
		if forced_start >= 0:
			break
		var prev := steps[k - 1]
		if not prev.has_storable_output():
			continue
		var need: int = steps[k].inputs.get(prev.output_item, 0)
		if need > 0:
			var plan := session.store.preview_take(prev.output_item, need, use_best_inputs)
			if plan.ok:
				start = k
				held_grade = plan.lowest_grade
				break
	for k in range(start, steps.size()):
		if k == forced_start:
			continue
		for item_id: StringName in steps[k].inputs:
			if k > 0 and item_id == steps[k - 1].output_item:
				continue
			var sub := session.catalog.recipe_producing(item_id)
			if sub == null or sub == p_recipe or depth >= MAX_PLAN_DEPTH:
				continue
			var need: int = steps[k].inputs[item_id]
			var plan := session.store.preview_take(item_id, need, use_best_inputs)
			if plan.ok:
				for s in sub.steps:
					var held := CraftChainEntry.new(sub, s, CraftChainEntry.Status.HELD, plan.lowest_grade)
					held.held_item = item_id
					held.held_qty = need
					entries.append(held)
			else:
				var short := need - session.store.count(item_id)
				for n in ceili(float(short) / maxi(sub.output_quantity(), 1)):
					_plan(sub, depth + 1)
	for k in steps.size():
		if k < start:
			var held := CraftChainEntry.new(p_recipe, steps[k], CraftChainEntry.Status.HELD, held_grade)
			if forced_start < 0:
				held.held_item = steps[start - 1].output_item
				held.held_qty = steps[start].inputs.get(held.held_item, 0)
			entries.append(held)
		else:
			entries.append(CraftChainEntry.new(p_recipe, steps[k]))


## Brings the grades shown on already-made chips in line with the input choice.
func _refresh_held() -> void:
	for e in entries:
		if e.status == CraftChainEntry.Status.HELD and e.held_item != &"" and e.held_qty > 0:
			var plan := session.store.preview_take(e.held_item, e.held_qty, use_best_inputs)
			if plan.ok:
				e.grade = plan.lowest_grade


func _next_pending(from: int) -> int:
	for i in range(from, entries.size()):
		if entries[i].status == CraftChainEntry.Status.PENDING:
			return i
	return -1


func _previous_step_name(i: int) -> String:
	return entries[i - 1].step.display_name if i > 0 and i <= entries.size() else "step"


## Works out what the step would consume, without consuming it:
## {missing: [String], takes: [{item_id, qty, best_first, min_grade}], inputs: [{item_id, qty,
## grade}], cap, cap_reason}. cap is the worst graded input (NONE if nothing limits the step).
func _prepare(e: CraftChainEntry, best_first: bool, min_grade: int) -> Dictionary:
	var missing: Array[String] = []
	var takes: Array[Dictionary] = []
	var inputs: Array[Dictionary] = []
	var cap := CraftGrade.NONE
	var cap_reason := ""
	if carry_active:
		cap = carry_grade
		cap_reason = "The %s before it was grade %s." % [_previous_step_name(entries.find(e)).to_lower(), CraftGrade.letter(carry_grade)]
	var rate := maxi(session.rules.grades.scrap_as_ore, 1)
	for item_id: StringName in e.step.inputs:
		var need: int = e.step.inputs[item_id]
		var sub: StringName = e.step.input_substitutes.get(item_id, &"")
		if sub != &"":
			var sub_units := mini(session.store.count(sub), ceili(float(need) / rate))
			if sub_units > 0:
				takes.append({"item_id": sub, "qty": sub_units, "best_first": true, "min_grade": CraftGrade.NONE})
				inputs.append({"item_id": sub, "qty": sub_units, "grade": CraftGrade.NONE})
				need = maxi(0, need - sub_units * rate)
		if need <= 0:
			continue
		var graded := CraftItems.is_graded(item_id)
		var plan := session.store.preview_take(item_id, need, best_first, min_grade if graded else CraftGrade.NONE)
		if not plan.ok:
			var have := session.store.count_at_least(item_id, min_grade) if graded else session.store.count(item_id)
			var wanted := CraftItems.base_name(item_id)
			if graded and min_grade >= CraftGrade.C:
				wanted += " at grade %s or better" % CraftGrade.letter(min_grade)
			missing.append("%d more %s" % [need - have, wanted])
			continue
		takes.append({"item_id": item_id, "qty": need, "best_first": best_first, "min_grade": min_grade if graded else CraftGrade.NONE})
		for t in plan.taken:
			inputs.append({"item_id": item_id, "qty": t.qty, "grade": t.grade})
		if plan.lowest_grade != CraftGrade.NONE and (cap == CraftGrade.NONE or plan.lowest_grade < cap):
			cap = plan.lowest_grade
			cap_reason = "Grade %s %s." % [CraftGrade.letter(cap), CraftItems.base_name(item_id).to_lower()]
	return {"missing": missing, "takes": takes, "inputs": inputs, "cap": cap, "cap_reason": cap_reason}


func _consume(prep: Dictionary) -> void:
	for t: Dictionary in prep.takes:
		session.store.take(t.item_id, t.qty, t.best_first, t.min_grade)


## Stamina a repeat draws from the pool: what the record spent, less what would have
## regenerated over its recorded time. Negative means the pool gains.
func _net_stamina(record: CraftRecord) -> float:
	return record.stamina - record.seconds * session.rules.stamina.working_stamina_regen_per_second


func _pick_repeat_record() -> CraftRecord:
	var e := current()
	var next: CraftChainEntry = entries[index + 1] if index + 1 < entries.size() else null
	var must_chain := not e.step.has_storable_output() and next != null and not next.step.automatic
	for option in repeat_options():
		if not option.ok:
			continue
		var record: CraftRecord = option.record
		if not must_chain:
			return record
		# The result cannot be stored: only start if the next step has a record that accepts it.
		var followers := session.progress.records_for(next.recipe.id, next.step.id)
		var t := session.progress.transmute_record(next.recipe.id, next.step.id)
		if t != null and session.progress.knows_transmutation(next.step.operation):
			followers.append(t)
		for f in followers:
			if f.input_grade == CraftGrade.NONE or f.input_grade <= record.grade:
				return record
	return null


func _new_review(e: CraftChainEntry, how: StringName, prep: Dictionary) -> CraftStepReview:
	var review := CraftStepReview.new()
	review.recipe_id = e.recipe.id
	review.step_id = e.step.id
	review.step_name = e.step.display_name
	review.operation = e.step.operation
	review.how = how
	review.inputs = prep.inputs
	review.cap_grade = prep.cap if prep.cap != CraftGrade.NONE else CraftGrade.S
	review.cap_reason = prep.cap_reason
	return review


## The step's grade is what the play earned, limited by its inputs.
func _apply_cap(review: CraftStepReview, earned: int) -> void:
	review.grade = earned
	if earned >= CraftGrade.C and review.cap_grade < earned:
		review.grade = review.cap_grade
		review.limited_by_inputs = true


func _record_from(review: CraftStepReview, e: CraftChainEntry, prep: Dictionary) -> CraftRecord:
	var record := CraftRecord.new()
	record.recipe_id = e.recipe.id
	record.step_id = e.step.id
	record.grade = review.grade
	record.input_grade = prep.cap
	record.mana = review.mana
	record.stamina = review.stamina
	record.work_units = review.work_units
	record.consumables = review.consumables.duplicate()
	record.seconds = review.seconds
	return record


## Produces the step's result (or the scrap of an F), moves the run on and announces it.
func _close(e: CraftChainEntry, review: CraftStepReview) -> void:
	var store := session.store
	e.review = review
	e.how = review.how
	e.grade = review.grade
	_open = {}
	if review.passed():
		e.status = CraftChainEntry.Status.DONE
		if e.step.has_storable_output():
			var out_grade := review.grade if CraftItems.is_graded(e.step.output_item) else CraftGrade.NONE
			var placed := store.add(e.step.output_item, e.step.output_quantity, out_grade)
			review.outputs.append({"item_id": e.step.output_item, "qty": e.step.output_quantity, "grade": out_grade})
			review.stored_on_rack = placed.stored
			if placed.lost > 0:
				review.notes.append("%d did not fit anywhere and were lost." % placed.lost)
			carry_active = false
			carry_grade = CraftGrade.NONE
		else:
			carry_active = true
			carry_grade = review.grade
	else:
		e.status = CraftChainEntry.Status.FAILED
		carry_active = false
		carry_grade = CraftGrade.NONE
		var scrap_qty := floori(e.step.metal_units * session.rules.grades.f_recovery_share)
		if e.step.scrap_item != &"" and scrap_qty > 0:
			store.add(e.step.scrap_item, scrap_qty)
			review.scrap = {"item_id": e.step.scrap_item, "qty": scrap_qty}
		for given: Dictionary in review.inputs:
			if e.step.f_returns_inputs.has(given.item_id):
				var back_grade: int = given.grade if CraftItems.is_graded(given.item_id) else CraftGrade.NONE
				store.add(given.item_id, given.qty, back_grade)
				review.returned.append({"item_id": given.item_id, "qty": given.qty, "grade": back_grade})
	review.safe_stop = not carry_active
	review.finished_item = review.passed() and entries.find(e) == entries.size() - 1
	var info := session.progress.level_info(session.rules, session.catalog, e.recipe.profession)
	review.level_after = info.level
	reviews.append(review)
	step_resolved.emit(review)
	Events.craft_step_finished.emit(e.recipe.id, e.step.id, e.step.operation, review.grade, review.how)
	if review.xp_gained > 0:
		Events.craft_xp_gained.emit(e.recipe.profession, review.xp_gained, session.progress.total_xp(e.recipe.profession))
	if not review.passed():
		_finish(&"failed")
	elif review.finished_item:
		result_item = e.step.output_item
		result_grade = review.grade
		_finish(&"completed")
	else:
		index = _next_pending(entries.find(e) + 1)
		state = State.READY


## Keeps the step in play as unfinished work and ends the run at a safe point.
func _suspend(e: CraftChainEntry, prep: Dictionary, result: CraftMinigameResult, w: CraftWorkpiece) -> void:
	if w == null:
		w = CraftWorkpiece.new()
		w.recipe_id = e.recipe.id
		w.step_id = e.step.id
		w.operation = e.step.operation
		w.material = e.recipe.material
		w.component = e.step.output_item
		w.quantity = e.step.output_quantity
		w.inputs.assign(prep.inputs)
		w.input_cap = prep.cap
		w.cap_reason = prep.cap_reason
		w.work_units = _open.units
	w.state = result.state
	w.stage = result.stage
	w.progress = result.progress
	w.precision_so_far = result.precision_so_far
	w.seconds = result.seconds
	w.stamina_spent += result.stamina_spent
	w.mana_spent += result.mana_spent
	for item_id in result.consumables:
		w.consumables[item_id] = w.consumables.get(item_id, 0) + result.consumables[item_id]
	for m in result.mistakes:
		if not w.mistakes.has(m):
			w.mistakes.append(m)
	if session.workshop != null:
		session.workshop.add_workpiece(w)
	_open = {}
	e.status = CraftChainEntry.Status.PENDING
	suspended_workpiece = w
	resume_workpiece = null
	state = State.READY
	suspended.emit(w)
	_finish(&"suspended")


func _finish(p_outcome: StringName) -> void:
	state = State.FINISHED
	outcome = p_outcome
	index = -1
	finished.emit(outcome)
	Events.craft_run_finished.emit(recipe.id, result_item, result_grade if p_outcome == &"completed" else CraftGrade.F if p_outcome == &"failed" else CraftGrade.NONE, outcome)
