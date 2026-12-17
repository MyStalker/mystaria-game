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
## Minigame seconds after which the step fails as a timeout (par x timeout_par_multiple; INF
## while time limits are off).
var timeout_seconds: float = INF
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
## True once Rascal has learned this step's transmutation (CraftProgress.knows_transmutation;
## the test workshop's "Transmutation learned" switch). Minigames may offer small transmuting
## actions with it, such as alloying's "Transmute back" that separates a mixed charge.
var transmutation_known: bool = false

## The workshop (tool wear, unfinished work) and Rascal's pack. May be null in bare tests.
var workshop: CraftWorkshop
var carried: Inventory
## Set when this step resumes unfinished work: the workpiece, whose `state` the minigame
## restores in _restore_state(). Null for a fresh start.
var workpiece: CraftWorkpiece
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


# --- Workpiece handling ---------------------------------------------------------------------------

## How the workpiece's material handles (speed, mass, impact pitch). See CraftHandling.
func handling() -> CraftHandling:
	return CraftHandling.for_material(material)


# --- Tools: speed on this material, wear and replacement ------------------------------------------

## Share of full work speed the tool in `role` gets on this workpiece (Boughsteel on Trufula 0.5).
func tool_speed(role: StringName) -> float:
	if material == null:
		return 1.0
	return material.speed_for_tool(implement(role).material)


## Wear multiplier for the tool in `role` on this workpiece (Boughsteel on Trufula 4).
func tool_wear_factor(role: StringName) -> float:
	if material == null:
		return 1.0
	return material.wear_for_tool(implement(role).material)


## Durability of the copy in `role`: {"durability", "max"}. max 0 = never wears.
func tool_condition(role: StringName) -> Dictionary:
	var imp := implement(role)
	if workshop == null or imp.kind != CraftImplement.Kind.TOOL or imp.missing:
		return {"durability": 0.0, "max": 0.0}
	var mx := workshop.wear.max_for(imp.item_id)
	return {"durability": workshop.wear.durability(imp.item_id, imp.grade, imp.copy_index) if mx > 0.0 else 0.0, "max": mx}


## Charges wear to the copy in `role`. `units` is in wear units BEFORE the workpiece's table:
## this applies tool_wear_factor(). Returns {"durability", "broken", "just_broke"}.
## CraftMinigame.wear_tool() wraps this with the break sound and signal.
func charge_wear(role: StringName, units: float) -> Dictionary:
	var imp := implement(role)
	if workshop == null or imp.kind != CraftImplement.Kind.TOOL or imp.missing or units <= 0.0:
		return {"durability": INF, "broken": false, "just_broke": false}
	return workshop.wear.charge(imp.item_id, imp.grade, imp.copy_index, units * tool_wear_factor(role))


## True if the copy in `role` is broken.
func tool_broken(role: StringName) -> bool:
	var imp := implement(role)
	return workshop != null and imp.kind == CraftImplement.Kind.TOOL and not imp.missing \
			and workshop.wear.is_broken(imp.item_id, imp.grade, imp.copy_index)


## Every copy of the tool design in `role` that Rascal has (for a tool tray), with which one is
## in hand: [{item_id, grade, index, durability, max, broken, material, equipped}].
func tool_copies(role: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if workshop == null:
		return out
	var imp := implement(role)
	for c in workshop.wear.copies_for_design(role, workshop.tool_places(carried)):
		c["equipped"] = c.item_id == imp.item_id and c.grade == imp.grade and c.index == imp.copy_index
		out.append(c)
	return out


## Takes another copy in hand for `role`. Refuses broken copies. Returns true on success.
func swap_tool(role: StringName, item_id: StringName, grade: int, index: int) -> bool:
	if workshop == null or workshop.wear.is_broken(item_id, grade, index):
		return false
	var imp := CraftImplements.tool(rules, role, item_id, grade, index)
	implements[role] = imp
	return true


## Swaps to the first working copy for `role` (preferring the fastest on this material).
## Returns false if none is left.
func swap_to_spare(role: StringName) -> bool:
	if workshop == null:
		return false
	var best := workshop.best_tool(role, carried, material)
	if best.is_empty():
		return false
	return swap_tool(role, best.item_id, best.grade, best.index)
