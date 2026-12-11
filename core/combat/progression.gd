class_name Progression
extends RefCounted
## Hero XP (approved slice balance): fixed rewards per defeated individual and one-time contract
## rewards. An individual awards its XP once, whether it is incapacitated, captured, killed or
## delivered (and later in Flow Mode). Contract XP is separate and also once. No level cap, no
## resource refill on level-up.

signal xp_awarded(amount: int, reason: StringName, source_id: StringName)
signal leveled_up(level: int)

var xp := 0
## individual id -> true
var defeated: Dictionary = {}
## contract id -> true
var contracts: Dictionary = {}


func level() -> int:
	return CombatRules.level_for_xp(xp)


## Awards an individual's combat XP once. Returns the XP actually granted (0 for a duplicate).
func award_defeat(individual_id: StringName, amount: int) -> int:
	if defeated.has(individual_id):
		return 0
	defeated[individual_id] = true
	return _add(amount, &"defeat", individual_id)


## Awards contract completion XP once. Returns the XP actually granted.
func award_contract(contract_id: StringName, amount: int) -> int:
	if contracts.has(contract_id):
		return 0
	contracts[contract_id] = true
	return _add(amount, &"contract", contract_id)


func _add(amount: int, reason: StringName, source: StringName) -> int:
	var before := level()
	xp += amount
	xp_awarded.emit(amount, reason, source)
	var after := level()
	if after > before:
		leveled_up.emit(after)
	return amount
