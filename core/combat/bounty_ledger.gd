class_name BountyLedger
extends RefCounted
## Captives and Dame Vespera's bounty contracts (Milestone 2). Pure state, no nodes.
##
## - Captives are persistent entities (Captive objects holding the restrained Combatant), not
##   inventory stacks. They follow Rascal between maps until delivered.
## - Delivery goes to Vespera only. Delivered captives are banked per archetype; the active
##   contract completes when enough of its archetype are banked (deliveries made before a contract
##   is active still count when it opens, so nothing captured early is wasted).
## - XP: enemy XP is awarded once per individual by Progression when the individual is first
##   incapacitated (or killed). Capture and delivery award nothing more. Contract completion XP is a
##   separate one-time award (Progression.award_contract dedupes by contract id).
## - The three Kharak leaders are unique: once captured, an identity retires and never respawns.

signal changed
signal contract_completed(contract: ContractDef, xp: int, silver: int)
signal contract_accepted(contract: ContractDef)

static var _persistent: BountyLedger

const CONFIG_PATH := "res://data/combat/bounty_config.tres"


class Captive:
	extends RefCounted
	var id: StringName
	var archetype: StringName
	var display_name := ""
	var combatant: Combatant
	var delivered := false


var config: BountyConfig
var progression: Progression
## Captives travelling with Rascal (not yet delivered), in capture order.
var captives: Array[Captive] = []
## Ids of every delivered individual (a delivery is never counted twice).
var delivered_ids: Dictionary = {}
## archetype -> delivered captives not yet consumed by a completed contract.
var banked: Dictionary = {}
## Index into config.contracts of the contract currently accepted (-1: none yet).
var active_index := -1
## contract id -> true once completed.
var completed: Dictionary = {}
var silver_earned := 0
## Unique identities (Kharak leaders) that were captured: never respawn.
var retired_uniques: Dictionary = {}
var starting_kit_given := false
var capture_tutorial_shown := false


static func get_persistent() -> BountyLedger:
	var hero := HeroSheet.get_persistent()
	if _persistent == null or _persistent.progression != hero.progression:
		_persistent = BountyLedger.new(load(CONFIG_PATH), hero.progression)
	return _persistent


static func reset_persistent() -> void:
	_persistent = null


func _init(p_config: BountyConfig = null, p_progression: Progression = null) -> void:
	config = p_config if p_config != null else BountyConfig.new()
	progression = p_progression if p_progression != null else Progression.new()
	if config.first_contract_preaccepted and not config.contracts.is_empty():
		active_index = 0


# --- Contracts ------------------------------------------------------------------------------

func active() -> ContractDef:
	if active_index < 0 or active_index >= config.contracts.size():
		return null
	var c := config.contracts[active_index]
	return null if completed.has(c.id) else c


## The contract Vespera would offer next (after the active one is completed), or null.
func next_offer() -> ContractDef:
	if active() != null:
		return null
	var i := active_index + 1
	return config.contracts[i] if i >= 0 and i < config.contracts.size() else null


func all_completed() -> bool:
	return completed.size() >= config.contracts.size()


## Accepts the next contract in sequence. Returns {contract, ropes} (ropes to hand to Rascal), or
## {} when nothing can be accepted.
func accept_next() -> Dictionary:
	var c := next_offer()
	if c == null:
		return {}
	active_index += 1
	contract_accepted.emit(c)
	changed.emit()
	return { "contract": c, "ropes": config.ropes_on_contract_accept }


## Live captives of the active contract's archetype delivered so far (capped at the requirement).
func progress(c: ContractDef = null) -> int:
	if c == null:
		c = active()
	if c == null:
		return 0
	return mini(c.required, banked.get(c.target_enemy, 0))


func escorted_of(archetype: StringName) -> int:
	var n := 0
	for k in captives:
		if k.archetype == archetype:
			n += 1
	return n


# --- Capture and delivery -------------------------------------------------------------------

## Registers a restrained individual as a persistent captive. No XP (already awarded once when it
## was incapacitated). Returns the Captive, or null if that individual is already a captive or
## was delivered.
func capture(c: Combatant) -> Captive:
	if delivered_ids.has(c.id):
		return null
	for k in captives:
		if k.id == c.id:
			return null
	var k := Captive.new()
	k.id = c.id
	k.archetype = c.def.id if c.def else &""
	k.display_name = c.display_name
	k.combatant = c
	captives.append(k)
	if c.def != null and c.def.unique:
		retired_uniques[c.id] = true
	changed.emit()
	return k


## Hands every escorted captive to Vespera, then completes the active contract if it is satisfied.
## Returns {delivered, ropes_returned, completed: Array[ContractDef], xp, silver}.
func deliver_all() -> Dictionary:
	var out := { "delivered": 0, "ropes_returned": 0, "completed": [], "xp": 0, "silver": 0 }
	for k in captives:
		if delivered_ids.has(k.id):
			continue
		delivered_ids[k.id] = true
		k.delivered = true
		banked[k.archetype] = banked.get(k.archetype, 0) + 1
		out.delivered += 1
	captives.clear()
	if config.ropes_returned_on_delivery:
		out.ropes_returned = out.delivered
	var done := try_complete()
	if not done.is_empty():
		out.completed.append(done.contract)
		out.xp += done.xp
		out.silver += done.silver
	changed.emit()
	return out


## Completes the active contract if enough of its captives are banked. Contract XP once.
## Returns {contract, xp, silver} or {}.
func try_complete() -> Dictionary:
	var c := active()
	if c == null or banked.get(c.target_enemy, 0) < c.required:
		return {}
	banked[c.target_enemy] -= c.required
	completed[c.id] = true
	silver_earned += c.silver
	var got := progression.award_contract(c.id, c.xp)
	contract_completed.emit(c, got, c.silver)
	changed.emit()
	return { "contract": c, "xp": got, "silver": c.silver }


# --- Unique identities ----------------------------------------------------------------------

## Kharak leader identities still at large (not captured), in order.
func available_uniques() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in config.unique_kharak_ids:
		if not retired_uniques.has(id) and not delivered_ids.has(id):
			out.append(id)
	return out


func unique_name(id: StringName) -> String:
	var i := config.unique_kharak_ids.find(id)
	return config.unique_kharak_names[i] if i >= 0 and i < config.unique_kharak_names.size() else String(id)
