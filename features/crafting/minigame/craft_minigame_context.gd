class_name CraftMinigameContext
extends RefCounted
## Everything a minigame is given for one step. Read-only for the minigame, apart from spending
## stamina and consumables through CraftMinigame's helpers.
## Full contract: features/crafting/MINIGAME_INTERFACE.md.

## The recipe and step being worked. `step.params` holds anything specific to this step.
var recipe: CraftRecipe
var step: CraftStepDef
## &"smelt", &"cast", &"forge", &"quench"... (the same as step.operation).
var operation: StringName
## What the step consumed: [{"item_id", "qty", "grade"}]. grade is CraftGrade.NONE for ore,
## coal and bought parts.
var inputs: Array[Dictionary] = []
## The best grade this step can end with, because of its inputs (CraftGrade.S when nothing
## limits it). Information only: the minigame must not lower its scores for it.
var input_cap: int = CraftGrade.S
## The material being worked (Boughsteel): temperatures and character. Never null in a real run.
var material: CraftMaterialDef
## Par time in minigame seconds. Fixed for the step; it never changes with tools.
var par_seconds: float = 30.0
## Minigame seconds after which the step fails as a timeout (par x timeout_par_multiple).
var timeout_seconds: float = 90.0
## The minigame's own settings resource, from its minigame.tres (`config`).
var config: Resource
## The shared clock. Use the `dt` handed to _tick() and elapsed(); never real time.
var clock: CraftClock
## Working stamina. Spend through CraftMinigame.spend_stamina() so the cost is recorded.
var stamina: CraftStamina
## The station the step runs at (null when practising without one). `station.state` is a
## dictionary the minigame may use to keep lasting state, such as oil left in the quench tank.
var station: CraftStation
## Where extra items come from (Rascal's pack, then the workshop's storage). Use
## CraftMinigame.consumable_count() and use_consumable() so what is used gets recorded.
var store: CraftStore
## All crafting rules, for anything else (rules.grades, rules.stamina...).
var rules: CraftRules
## A seed for any randomness, so scripted players can be repeated exactly.
var rng_seed: int = 0
## True in practice mode and on the bench: nothing is consumed, recorded or paid.
var practice: bool = false

## role -> CraftImplement. Roles are the step's tool designs (&"hammer"), the station kind
## (&"furnace") and the station's part slots (&"bellows").
var implements: Dictionary = {}


## The implement for a role. Never null: a role nothing fills gives a neutral best-grade
## stand-in (and a warning), so a minigame can always run.
func implement(role: StringName) -> CraftImplement:
	if implements.has(role):
		return implements[role]
	push_warning("Crafting minigame asked for implement '%s', which step %s/%s does not provide" % [role, recipe.id if recipe else &"?", step.id if step else &"?"])
	var imp := CraftImplements.stand_in(rules, role)
	implements[role] = imp
	return imp


func has_implement(role: StringName) -> bool:
	return implements.has(role) and not (implements[role] as CraftImplement).missing


func power(role: StringName) -> float:
	return implement(role).power


func precision(role: StringName) -> float:
	return implement(role).precision


## 0 (none) to 1 (strong): how much visible sway the implement adds.
func sway(role: StringName) -> float:
	return implement(role).sway


## Working stamina one named action costs (stamina.tres, action_costs).
func stamina_cost(action: StringName) -> float:
	return rules.stamina.cost(action)


## The forge's room for error for this step: 1.0 with the A forge, more with a better forge, less
## with a worse one (stations.tres, `tolerance`). Minigames widen or narrow their forgiving
## zones by it. 1.0 when the step uses no station.
func tolerance() -> float:
	if step != null and step.station != &"" and implements.has(step.station):
		return maxf((implements[step.station] as CraftImplement).tolerance, 0.05)
	if station != null and rules != null:
		var tier := rules.stations.find(station.tier_id)
		if tier != null:
			return maxf(tier.tolerance, 0.05)
	return 1.0
