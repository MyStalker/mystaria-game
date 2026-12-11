class_name CraftVitals
extends RefCounted
## Crafting's view of Rascal's mana and work energy. In a running world it wraps survival's
## PlayerStats (so crafting spends the same mana, food and water as mining). Stand-alone (tests,
## the minigame bench, the test workshop scene) it keeps simple numbers of its own.

signal changed

var stats: PlayerStats
var _mana: float = 100.0
var _max_mana: float = 100.0
## Stand-alone only: work units are always affordable unless this is false.
var standalone_can_work: bool = true
## Work units charged through try_spend_work so far (for tests and the debug panel).
var work_units_spent: float = 0.0


static func standalone(p_max_mana: float = 100.0) -> CraftVitals:
	var v := CraftVitals.new()
	v._max_mana = p_max_mana
	v._mana = p_max_mana
	return v


static func from_stats(p_stats: PlayerStats) -> CraftVitals:
	var v := CraftVitals.new()
	v.stats = p_stats
	if p_stats != null:
		# A method callable, not a lambda: a lambda would keep `v` alive for ever.
		p_stats.changed.connect(v._on_stats_changed)
	return v


func _on_stats_changed() -> void:
	changed.emit()


func mana() -> float:
	return stats.mana if stats != null else _mana


func max_mana() -> float:
	return stats.config.max_mana if stats != null else _max_mana


func set_mana(value: float) -> void:
	var v := clampf(value, 0.0, max_mana())
	if stats != null:
		stats.mana = v
		stats.changed.emit()
	else:
		_mana = v
		changed.emit()


## Pays `amount` of real mana. All or nothing.
func spend_mana(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if mana() + 0.0001 < amount:
		return false
	set_mana(mana() - amount)
	return true


func can_work(units: float) -> bool:
	return stats.can_work(units) if stats != null else standalone_can_work


## Mana that `units` of work would draw right now because food or water is short.
func work_mana_cost(units: float) -> float:
	return stats.work_cost(units).mana if stats != null else 0.0


## Food and water for `units` of work, through survival's existing rule (mana covers a shortage).
func try_spend_work(units: float) -> bool:
	if units <= 0.0:
		return true
	var ok := stats.try_spend_work(units) if stats != null else standalone_can_work
	if ok:
		work_units_spent += units
	return ok
