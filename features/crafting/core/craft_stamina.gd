class_name CraftStamina
extends RefCounted
## Working stamina (BLACKSMITHING_DESIGN.md section 7): a renewable pool sized as a fraction of
## maximum mana. Crafting actions spend it; whatever the pool cannot cover is paid in real mana.
## With no mana left either, the action is refused and has to wait for the pool to refill.

signal changed

var config: CraftStaminaConfig
var vitals: CraftVitals
var current: float


func _init(p_config: CraftStaminaConfig, p_vitals: CraftVitals) -> void:
	config = p_config
	vitals = p_vitals
	current = capacity()


func capacity() -> float:
	return vitals.max_mana() * config.working_stamina_fraction


## Free regeneration for `seconds` of minigame time.
func regen(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var before := current
	current = minf(capacity(), current + seconds * config.working_stamina_regen_per_second)
	if current != before:
		changed.emit()


## What spending `amount` would take right now: {from_pool, from_mana, affordable}.
func cost(amount: float) -> Dictionary:
	var need := maxf(amount, 0.0)
	var from_pool := minf(current, need)
	var from_mana := (need - from_pool) * config.stamina_overdraft_to_mana
	return {"from_pool": from_pool, "from_mana": from_mana, "affordable": from_mana <= vitals.mana() + 0.0001}


func can_spend(amount: float) -> bool:
	return cost(amount).affordable


## Spends `amount`: the pool first, then real mana. Returns {ok, from_pool, from_mana}; when it
## cannot be afforded nothing is spent and ok is false.
func spend(amount: float) -> Dictionary:
	var c := cost(amount)
	if not c.affordable:
		return {"ok": false, "from_pool": 0.0, "from_mana": 0.0}
	current = maxf(0.0, current - c.from_pool)
	if c.from_mana > 0.0:
		vitals.spend_mana(minf(c.from_mana, vitals.mana()))
	changed.emit()
	return {"ok": true, "from_pool": c.from_pool, "from_mana": c.from_mana}


func refill() -> void:
	current = capacity()
	changed.emit()
