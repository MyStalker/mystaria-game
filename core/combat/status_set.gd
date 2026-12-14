class_name StatusSet
extends RefCounted
## One character's statuses: pure data with a `changed` signal. Rascal's set lives on PlayerStats
## (so it survives mode and map switches and the HUD and character panel can read it); each enemy
## Combatant owns its own. Rules that add, escalate and remove statuses live in Encounter, following
## the Codex unified status engine (35_Magical_Media_and_Contests.md, Nov 22 2026).
##
## Each status keeps its accumulated buildup, its current severity and the round of its last new
## application (the three-round accumulation window).

enum Severity { NONE, STANDARD, ADVANCED }

signal changed

## id -> {buildup: int, severity: int, applied_round: int, standard_at: int, advanced_at: int}
## `standard_at` / `advanced_at` are the thresholds recorded when the status last landed (1x and 2x
## effective status HP then), used for display fractions.
var _entries := {}


func has(id: StringName) -> bool:
	return _entries.has(id)


func is_empty() -> bool:
	return _entries.is_empty()


func severity(id: StringName) -> int:
	return _entries[id].severity if _entries.has(id) else Severity.NONE


func buildup(id: StringName) -> int:
	return _entries[id].buildup if _entries.has(id) else 0


func raw(id: StringName) -> Dictionary:
	return _entries.get(id, {})


## Sets a status entry wholesale (Encounter calls this after resolving buildup and severity).
func put(id: StringName, p_buildup: int, p_severity: int, applied_round: int, standard_at: int, advanced_at: int) -> void:
	_entries[id] = { "buildup": p_buildup, "severity": p_severity, "applied_round": applied_round,
		"standard_at": standard_at, "advanced_at": advanced_at }
	changed.emit()


func remove(id: StringName) -> void:
	if _entries.erase(id):
		changed.emit()


## Removes every status flagged as a combat status (StatusCatalog `combat`). Returns the ids removed.
func clear_combat() -> Array[StringName]:
	var gone: Array[StringName] = []
	for id: StringName in _entries.keys():
		if StatusCatalog.is_combat(id):
			gone.append(id)
	for id in gone:
		_entries.erase(id)
	if not gone.is_empty():
		changed.emit()
	return gone


func clear() -> void:
	if _entries.is_empty():
		return
	_entries.clear()
	changed.emit()


## Display entries in a stable order (catalog order). Each:
## {id, name, icon (res:// path or ""), color, severity, buildup, fraction (0..1 of the advanced
## threshold), standard_fraction (where the standard mark sits on that bar), stacks}
func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order := StatusCatalog.ids()
	var keys: Array = _entries.keys()
	keys.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ia := order.find(a)
		var ib := order.find(b)
		return (ia if ia >= 0 else 999) < (ib if ib >= 0 else 999))
	for id: StringName in keys:
		var e: Dictionary = _entries[id]
		var d := StatusCatalog.def(id)
		var adv: int = maxi(1, e.advanced_at)
		out.append({
			"id": id, "name": d.name, "icon": d.icon, "color": d.color,
			"severity": e.severity, "buildup": e.buildup,
			"fraction": clampf(float(e.buildup) / float(adv), 0.0, 1.0),
			"standard_fraction": clampf(float(e.standard_at) / float(adv), 0.0, 1.0),
			"stacks": 1,
		})
	return out
