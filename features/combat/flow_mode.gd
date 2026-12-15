class_name FlowMode
extends RefCounted
## Flow Mode's settings (TACTICAL_COMBAT_DESIGN "Flow Mode", "Final Flow Mode settings revision",
## "Final pre-combat Flow Mode approval"), saved to user://flow_mode.cfg:
## - the master toggle (tap the Flow Mode hotkey, or the switch in the settings panel);
## - whether the fixed Flow Mode button shows on the hotbar (the design makes it hideable);
## - eligibility per opening context: party ambush, normal encounter, enemy ambush (approved
##   initial defaults on / on / off);
## - the two interruption limits, each switched on or off on its own: cumulative HP damage and
##   cumulative mana spent in one encounter, as a percentage of the maximum.
## Settings only. The pre-combat simulation that would read them is not built (the design leaves
## its abstractions, risk estimator and threshold semantics open), so nothing in combat reads this
## state and turning Flow Mode on changes no outcome. Bosses stay exempt whatever is set here.
## Stalker set the limit defaults to 10% health and 10% mana (2026-12-15). The range and the
## threshold semantics are still UI choices that the design leaves open.
## The panel that edits this is FlowModePanel (features/combat/flow_mode_panel.gd).

signal changed

## Opening contexts, in panel order.
const PARTY_AMBUSH := &"party_ambush"
const NORMAL := &"normal"
const ENEMY_AMBUSH := &"enemy_ambush"
const OPENINGS: Array[StringName] = [PARTY_AMBUSH, NORMAL, ENEMY_AMBUSH]
## Approved initial defaults (on / on / off).
const DEFAULT_ELIGIBLE := { PARTY_AMBUSH: true, NORMAL: true, ENEMY_AMBUSH: false }
## Limits: whole percent of the maximum. Defaults 10% / 10% (Stalker, 2026-12-15).
const LIMIT_MIN := 5
const LIMIT_MAX := 100
const LIMIT_STEP := 5
const DEFAULT_HP_LIMIT_ON := true
const DEFAULT_HP_LIMIT := 10
const DEFAULT_MP_LIMIT_ON := true
const DEFAULT_MP_LIMIT := 10

const PATH := "user://flow_mode.cfg"
const SECTION := "flow_mode"
## Tests switch this off so they never touch the player's settings file.
static var persist: bool = true
## Where the settings are saved (tests point it at a scratch file to check persistence).
static var path := PATH
static var _instance: FlowMode

## Master toggle.
var enabled := false
## Whether the button is shown on the hotbar.
var button_visible := true
## Opening context -> eligible.
var eligible: Dictionary = DEFAULT_ELIGIBLE.duplicate()
var hp_limit_on := DEFAULT_HP_LIMIT_ON
var hp_limit := DEFAULT_HP_LIMIT
var mp_limit_on := DEFAULT_MP_LIMIT_ON
var mp_limit := DEFAULT_MP_LIMIT


## The shared settings, loaded from the file on first use (when persist is on).
static func state() -> FlowMode:
	if _instance == null:
		_instance = FlowMode.new()
		_instance.load_file()
	return _instance


## Forgets the shared settings: the next state() starts from the defaults (or the file).
static func reset() -> void:
	_instance = null


## Readable name of an opening context.
static func opening_name(opening: StringName) -> String:
	match opening:
		PARTY_AMBUSH:
			return "We ambush the enemies"
		NORMAL:
			return "Ordinary encounter"
		ENEMY_AMBUSH:
			return "Enemies ambush us"
	return String(opening)


func set_enabled(on: bool) -> void:
	if on != enabled:
		enabled = on
		_changed()


func toggle() -> void:
	set_enabled(not enabled)


func set_button_visible(on: bool) -> void:
	if on != button_visible:
		button_visible = on
		_changed()


func is_eligible(opening: StringName) -> bool:
	return bool(eligible.get(opening, false))


func set_eligible(opening: StringName, on: bool) -> void:
	if opening not in OPENINGS or is_eligible(opening) == on:
		return
	eligible[opening] = on
	_changed()


func set_hp_limit_on(on: bool) -> void:
	if on != hp_limit_on:
		hp_limit_on = on
		_changed()


func set_hp_limit(percent: int) -> void:
	var v := _clamp_limit(percent)
	if v != hp_limit:
		hp_limit = v
		_changed()


func set_mp_limit_on(on: bool) -> void:
	if on != mp_limit_on:
		mp_limit_on = on
		_changed()


func set_mp_limit(percent: int) -> void:
	var v := _clamp_limit(percent)
	if v != mp_limit:
		mp_limit = v
		_changed()


## Every setting except the master toggle back to its default (the button shows again).
func restore_defaults() -> void:
	button_visible = true
	eligible = DEFAULT_ELIGIBLE.duplicate()
	hp_limit_on = DEFAULT_HP_LIMIT_ON
	hp_limit = DEFAULT_HP_LIMIT
	mp_limit_on = DEFAULT_MP_LIMIT_ON
	mp_limit = DEFAULT_MP_LIMIT
	_changed()


## True when every setting restore_defaults() covers is at its default.
func at_defaults() -> bool:
	return button_visible and eligible == DEFAULT_ELIGIBLE and hp_limit_on == DEFAULT_HP_LIMIT_ON \
			and hp_limit == DEFAULT_HP_LIMIT and mp_limit_on == DEFAULT_MP_LIMIT_ON \
			and mp_limit == DEFAULT_MP_LIMIT


func to_dict() -> Dictionary:
	var elig := {}
	for o: StringName in OPENINGS:
		elig[String(o)] = is_eligible(o)
	return { "enabled": enabled, "button_visible": button_visible, "eligible": elig,
		"hp_limit_on": hp_limit_on, "hp_limit": hp_limit,
		"mp_limit_on": mp_limit_on, "mp_limit": mp_limit }


## Reads `d` (from to_dict); anything missing or of the wrong type keeps its current value.
func from_dict(d: Dictionary) -> void:
	enabled = _bool(d, "enabled", enabled)
	button_visible = _bool(d, "button_visible", button_visible)
	var elig: Variant = d.get("eligible", {})
	if elig is Dictionary:
		for o: StringName in OPENINGS:
			eligible[o] = _bool(elig, String(o), is_eligible(o))
	hp_limit_on = _bool(d, "hp_limit_on", hp_limit_on)
	mp_limit_on = _bool(d, "mp_limit_on", mp_limit_on)
	if typeof(d.get("hp_limit")) in [TYPE_INT, TYPE_FLOAT]:
		hp_limit = _clamp_limit(int(d["hp_limit"]))
	if typeof(d.get("mp_limit")) in [TYPE_INT, TYPE_FLOAT]:
		mp_limit = _clamp_limit(int(d["mp_limit"]))


func load_file() -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section(SECTION):
		return
	var d := {}
	for key in file.get_section_keys(SECTION):
		d[key] = file.get_value(SECTION, key)
	from_dict(d)


func save_file() -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	var d := to_dict()
	for key: String in d:
		file.set_value(SECTION, key, d[key])
	file.save(path)


func _changed() -> void:
	save_file()
	changed.emit()


static func _clamp_limit(percent: int) -> int:
	return clampi(snappedi(percent, LIMIT_STEP), LIMIT_MIN, LIMIT_MAX)


static func _bool(d: Dictionary, key: String, fallback: bool) -> bool:
	var v: Variant = d.get(key)
	return bool(v) if typeof(v) == TYPE_BOOL else fallback
