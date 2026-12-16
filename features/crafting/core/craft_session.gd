class_name CraftSession
extends RefCounted
## Everything one crafting sitting needs, in one bundle: the rules, the content, Rascal's
## inventory, the workshop, his progress, his mana and working stamina, and the minigame clock.
## The crafting screen, the tests and the minigame bench all build one of these.

var rules: CraftRules
var catalog: CraftCatalog
## Rascal's carried inventory.
var inventory: Inventory
var workshop: CraftWorkshop
var progress: CraftProgress
var vitals: CraftVitals
var stamina: CraftStamina
var clock: CraftClock = CraftClock.new()
## Carried inventory first, then the workshop's storage.
var store: CraftStore


## A complete session that depends on nothing else in the game: its own inventory, mana and
## workshop. Options (all optional): "rules", "catalog", "inventory", "workshop", "progress",
## "vitals", "max_mana", "kit_grade" (CraftGrade), "station_tier" (&"low" / &"high"), "speed".
static func standalone(options: Dictionary = {}) -> CraftSession:
	var s := CraftSession.new()
	s.rules = options.get("rules", CraftRules.load_default())
	s.catalog = options.get("catalog", CraftCatalog.load_default())
	s.inventory = options.get("inventory", Inventory.new(24))
	s.workshop = options.get("workshop", CraftWorkshop.build_default(s.rules, s.catalog))
	s.progress = options.get("progress", CraftProgress.new())
	s.vitals = options.get("vitals", CraftVitals.standalone(options.get("max_mana", 100.0)))
	s.finish_setup()
	if options.has("kit_grade"):
		s.workshop.set_kit(s.rules, options.kit_grade)
	if options.has("station_tier"):
		s.workshop.set_all_tiers(options.station_tier)
	s.clock.speed = options.get("speed", s.rules.speed.default_speed)
	return s


## Call after filling in the fields by hand: builds the stamina pool and the store, and learns
## the transmutations the config grants from the start.
func finish_setup() -> void:
	if stamina == null:
		stamina = CraftStamina.new(rules.stamina, vitals)
	store = CraftStore.new([inventory, workshop.rack if workshop != null else null])
	for op in rules.transmutation.unlocked_at_start:
		if not progress.knows_transmutation(op):
			progress.learn_transmutation(op)


## Work units a step charges when it starts.
func work_units(step: CraftStepDef) -> float:
	return step.work_units if step.work_units >= 0.0 else rules.stamina.work_units(step.operation)


## The context handed to a minigame for one step. `inputs` is what the step consumed
## ([{item_id, qty, grade}]); `input_cap` the best grade those inputs allow.
func build_context(recipe: CraftRecipe, step: CraftStepDef, inputs: Array[Dictionary] = [], input_cap: int = CraftGrade.S, practice: bool = false) -> CraftMinigameContext:
	var ctx := CraftMinigameContext.new()
	ctx.recipe = recipe
	ctx.step = step
	ctx.operation = step.operation
	ctx.inputs = inputs
	ctx.input_cap = input_cap if input_cap != CraftGrade.NONE else CraftGrade.S
	ctx.material = rules.materials.find(recipe.material)
	ctx.par_seconds = step.par_seconds
	ctx.timeout_seconds = step.par_seconds * rules.grades.timeout_par_multiple
	ctx.config = CraftMinigames.find(step.operation).config
	ctx.clock = clock
	ctx.stamina = stamina
	ctx.station = workshop.station(step.station) if workshop != null else null
	ctx.store = store
	ctx.rules = rules
	ctx.rng_seed = hash("%s/%s/%d" % [recipe.id, step.id, Time.get_ticks_usec()]) if not practice else 12345
	ctx.practice = practice
	ctx.workshop = workshop
	ctx.carried = inventory
	ctx.transmutation_known = progress != null and progress.knows_transmutation(step.operation)
	ctx.implements = CraftImplements.for_step(rules, workshop, inventory, step, [], ctx.material)
	return ctx


## Starts a run for a recipe. See CraftRun.
func start_run(recipe_id: StringName) -> CraftRun:
	var recipe := catalog.recipe(recipe_id)
	if recipe == null:
		push_error("CraftSession: unknown recipe '%s'" % recipe_id)
		return null
	return CraftRun.new(self, recipe)


## Makes `count` copies of a recipe from records, one whole run after another (instant, no XP).
## Stops at the first run that cannot be repeated all the way; a run stopped partway keeps what
## it made (stop at a safe point). Returns {"made", "reviews" (the last run's), "run" (the last
## run), "error" (why it stopped early, or "")}.
func make_from_records(recipe_id: StringName, count: int) -> Dictionary:
	var out := {"made": 0, "reviews": [] as Array[CraftStepReview], "run": null, "error": ""}
	for i in maxi(count, 0):
		var r := start_run(recipe_id)
		if r == null:
			break
		out.run = r
		var reviews: Array[CraftStepReview] = r.repeat_all()
		out.reviews = reviews
		if r.outcome != &"completed":
			out.error = r.last_error if r.last_error != "" else "A step has no usable record."
			if not r.is_finished():
				r.stop()
			break
		out.made += 1
	return out


## Starts a run that picks up unfinished work where it was put down.
func resume_run(w: CraftWorkpiece) -> CraftRun:
	var recipe := catalog.recipe(w.recipe_id)
	if recipe == null or recipe.step(w.step_id) == null:
		push_error("CraftSession: unfinished work for unknown recipe step '%s/%s'" % [w.recipe_id, w.step_id])
		return null
	return CraftRun.new(self, recipe, w)
