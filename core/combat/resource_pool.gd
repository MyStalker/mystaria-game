class_name ResourcePool
extends RefCounted
## A combatant's HP, Shimmer reserve and MP. Enemies own one of these. Rascal uses
## PlayerStatsPool, which reads and writes survival's PlayerStats so there is exactly one
## authoritative copy of his health and mana.
##
## Shimmer (Codex 22, Nov 22 "Shimmer Guard rules"): reserve = 100% of max ordinary HP. Ordinary HP
## takes damage first; overflow from the hit that exhausts it carries into the reserve (the proposed
## normal resolution; exact edge still open in canon). While the Guard is intact and DORMANT, one hit
## whose post-armor damage reaches ceil(51% of combined max) is negated and breaks the Guard.

enum Shimmer { NONE, DORMANT, ACTIVE, BROKEN }

signal changed

var hp: int
var max_hp: int
var mp: int
var max_mp: int
var shimmer: int = 0
var max_shimmer: int = 0
var shimmer_state: Shimmer = Shimmer.NONE


func _init(p_max_hp: int = 1, p_max_mp: int = 0, has_shimmer: bool = false) -> void:
	max_hp = p_max_hp
	hp = p_max_hp
	max_mp = p_max_mp
	mp = p_max_mp
	if has_shimmer:
		max_shimmer = p_max_hp
		shimmer = p_max_hp
		shimmer_state = Shimmer.DORMANT


func get_hp() -> int: return hp
func get_max_hp() -> int: return max_hp
func get_shimmer() -> int: return shimmer
func get_max_shimmer() -> int: return max_shimmer
func get_shimmer_state() -> Shimmer: return shimmer_state
func get_mp() -> int: return mp
func get_max_mp() -> int: return max_mp


## Total protection left (ordinary HP plus any active or dormant reserve).
func total() -> int:
	return get_hp() + (get_shimmer() if get_shimmer_state() in [Shimmer.DORMANT, Shimmer.ACTIVE] else 0)


## Applies post-armor damage. Returns {hp, shimmer, emergency_break, shimmer_activated}.
func take_damage(amount: int) -> Dictionary:
	var out := { "hp": 0, "shimmer": 0, "emergency_break": false, "shimmer_activated": false }
	if amount <= 0:
		return out
	var state := get_shimmer_state()
	if state == Shimmer.DORMANT and amount >= CombatRules.emergency_break_threshold(get_max_hp(), get_max_shimmer()):
		_set_shimmer(0, Shimmer.BROKEN)
		out.emergency_break = true
		changed.emit()
		return out
	var cur := get_hp()
	var to_hp := mini(cur, amount)
	_set_hp(cur - to_hp)
	out.hp = to_hp
	var rest := amount - to_hp
	if get_hp() <= 0 and get_shimmer_state() == Shimmer.DORMANT:
		_set_shimmer(get_shimmer(), Shimmer.ACTIVE)
		out.shimmer_activated = true
	if rest > 0 and get_shimmer_state() == Shimmer.ACTIVE:
		var s := get_shimmer()
		var to_s := mini(s, rest)
		_set_shimmer(s - to_s, Shimmer.ACTIVE)
		out.shimmer = to_s
	changed.emit()
	return out


func spend_mp(amount: int) -> bool:
	if amount > get_mp():
		return false
	_set_mp(get_mp() - amount)
	changed.emit()
	return true


# Storage hooks (PlayerStatsPool overrides these).
func _set_hp(v: int) -> void: hp = maxi(0, v)
func _set_mp(v: int) -> void: mp = maxi(0, v)
func _set_shimmer(v: int, state: Shimmer) -> void:
	shimmer = maxi(0, v)
	shimmer_state = state
