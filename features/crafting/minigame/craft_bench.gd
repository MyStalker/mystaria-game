class_name CraftBench
## Runs a minigame outside a real crafting run: for automated tests, scripted players and
## practice. Nothing is consumed, recorded or paid.
##
##     var ctx := CraftBench.context(&"boughsteel_billets", &"smelt",
##             {"kit_grade": CraftGrade.C, "station_tier": &"low"})
##     var game := CraftBench.open(CraftMinigames.find(&"smelt").scene, ctx, self)
##     var result := CraftBench.play(game, func(g: CraftMinigame, dt: float) -> void: g.pump())
##     var verdict := CraftBench.judge(ctx.rules, result)   # {"score": 97.2, "grade": CraftGrade.S}

## A context for one recipe step. Options (all optional):
##   "kit_grade"     grade of the tool kit, CraftGrade.C to CraftGrade.S (default: the starting kit)
##   "station_tier"  &"low" or &"high" for every station (default: the starting tier)
##   "speed"         minigame speed, 1.0 = normal, 0.5 = the slowest slider setting
##   "input_cap"     the best grade the inputs allow (default S)
##   "seed"          rng seed handed to the minigame
##   "config"        a settings resource to use instead of the one in the minigame's minigame.tres
##   "rules", "catalog", "max_mana", "session"   to supply your own
static func context(recipe_id: StringName, step_id: StringName, options: Dictionary = {}) -> CraftMinigameContext:
	var session: CraftSession = options.get("session", CraftSession.standalone(options))
	var recipe := session.catalog.recipe(recipe_id)
	assert(recipe != null, "CraftBench: unknown recipe '%s'" % recipe_id)
	var step := recipe.step(step_id)
	assert(step != null, "CraftBench: recipe '%s' has no step '%s'" % [recipe_id, step_id])
	var ctx := session.build_context(recipe, step, [], options.get("input_cap", CraftGrade.S), true)
	ctx.rng_seed = options.get("seed", ctx.rng_seed)
	if options.has("config"):
		ctx.config = options.config
	return ctx


## Instantiates a minigame scene under `parent`, switched to manual ticking, and begins it.
static func open(scene: PackedScene, ctx: CraftMinigameContext, parent: Node) -> CraftMinigame:
	var game := scene.instantiate() as CraftMinigame
	assert(game != null, "CraftBench: the scene's root must extend CraftMinigame")
	game.manual_ticking = true
	parent.add_child(game)
	game.begin(ctx)
	return game


## Drives a begun minigame to its end with a scripted player. `player` is called before every
## step as player.call(minigame, minigame_seconds_about_to_pass) and acts by calling the
## minigame's own action methods. `real_step` is the frame length in real seconds. Returns the
## result; if the minigame has not ended after `max_real_seconds`, a failed &"bench_timeout".
static func play(game: CraftMinigame, player: Callable = Callable(), real_step: float = 1.0 / 60.0, max_real_seconds: float = 900.0) -> CraftMinigameResult:
	var t := 0.0
	while game.running and t < max_real_seconds:
		if player.is_valid():
			player.call(game, real_step * game.context.clock.speed)
		if game.running:
			game.advance(real_step)
		t += real_step
	if game.running:
		game.fail(&"bench_timeout", "The scripted player never finished.")
	return game.result


## The score and grade the crafting core gives a result: {"score": 0-100, "grade": CraftGrade}.
## Failed results are an F. Tool and station grades play no part.
static func judge(rules: CraftRules, result: CraftMinigameResult) -> Dictionary:
	var score := rules.grades.score(result.speed_score, result.precision_score, result.speed_weight, result.precision_weight)
	return {"score": score, "grade": CraftGrade.F if result.failed else rules.grades.grade_for_score(score)}
