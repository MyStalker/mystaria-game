class_name EnemyStamina
extends RefCounted
## Overworld enemy sprinting (TACTICAL_COMBAT_DESIGN: "Enemies spend mana sprinting and generally
## stop sprinting at half mana"). Pure: works on the enemy's own ResourcePool MP.
##
## An enemy that wants to chase sprints while its MP is above `sprint_stop_fraction` of max (half),
## paying `sprint_mp_per_tile`. Once it stops it walks until MP is back to `sprint_resume_fraction`
## (PROVISIONAL hysteresis so it doesn't flicker at the threshold). MP comes back at
## `mp_regen_per_second` whenever it is not sprinting. Fractional costs accumulate.

var sprinting := false
var _spend_acc := 0.0
var _regen_acc := 0.0


## Decides whether to sprint this frame. `wants_chase`: the enemy is pursuing a target.
func update(pool: ResourcePool, def: EnemyDef, wants_chase: bool) -> bool:
	var mx := pool.get_max_mp()
	if mx <= 0 or not wants_chase:
		sprinting = false
		return false
	var frac := float(pool.get_mp()) / mx
	if sprinting and frac <= def.sprint_stop_fraction + 0.0001:
		sprinting = false
	elif not sprinting and frac >= def.sprint_resume_fraction - 0.0001:
		sprinting = true
	return sprinting


## Pays for `tiles` sprinted, never taking MP below the stop threshold's floor of zero.
func spend(pool: ResourcePool, def: EnemyDef, tiles: float) -> void:
	_spend_acc += maxf(0.0, tiles) * def.sprint_mp_per_tile
	var whole := floori(_spend_acc)
	if whole > 0:
		_spend_acc -= whole
		pool.spend_mp(mini(whole, pool.get_mp()))


## Regenerates MP for `seconds` spent not sprinting.
func regen(pool: ResourcePool, def: EnemyDef, seconds: float) -> void:
	if pool.get_mp() >= pool.get_max_mp():
		_regen_acc = 0.0
		return
	_regen_acc += maxf(0.0, seconds) * def.mp_regen_per_second
	var whole := floori(_regen_acc)
	if whole > 0:
		_regen_acc -= whole
		pool._set_mp(mini(pool.get_max_mp(), pool.get_mp() + whole))
		pool.changed.emit()
