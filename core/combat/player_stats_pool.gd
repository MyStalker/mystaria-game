class_name PlayerStatsPool
extends ResourcePool
## Rascal's combat resources, stored in survival's PlayerStats (the single authority). Nothing is
## copied: every read and write goes straight to PlayerStats, so HP and mana carry across mode
## switches and maps exactly as survival already does.
##
## MP: survival mana is the 100-point work-energy pool; Codex MP is on a different scale. Milestone 1
## spends no MP in combat, so the pool only exposes survival mana for display (open decision).

var stats: PlayerStats


func _init(p_stats: PlayerStats) -> void:
	stats = p_stats
	stats.changed.connect(func() -> void: changed.emit())


func get_hp() -> int: return roundi(stats.health)
func get_max_hp() -> int: return roundi(stats.config.max_health)
func get_shimmer() -> int: return roundi(stats.shimmer)
func get_max_shimmer() -> int: return roundi(stats.max_shimmer())
func get_shimmer_state() -> Shimmer: return stats.shimmer_state as Shimmer
func get_mp() -> int: return roundi(stats.mana)
func get_max_mp() -> int: return roundi(stats.config.max_mana)


func take_damage(amount: int) -> Dictionary:
	var before := get_hp()
	var out := super.take_damage(amount)
	# Survival listeners (audio, HUD flash) hear about ordinary HP loss the usual way.
	if before - get_hp() > 0:
		Events.player_damaged.emit(float(before - get_hp()), &"combat")
	return out


func _set_hp(v: int) -> void:
	stats.health = clampf(float(v), 0.0, stats.config.max_health)
	stats.changed.emit()


func _set_mp(v: int) -> void:
	stats.mana = clampf(float(v), 0.0, stats.config.max_mana)
	stats.changed.emit()


func _set_shimmer(v: int, state: Shimmer) -> void:
	stats.shimmer = clampf(float(v), 0.0, stats.max_shimmer())
	stats.shimmer_state = state
	stats.changed.emit()
