class_name WaterReservoir
extends RefCounted
## A Wakecraft implement's mobile water reservoir (TACTICAL_COMBAT_DESIGN.md, approved): potable,
## refilled from environmental water (walking through deep water or a river, or drawing on purpose)
## and from carried water containers. Units are puddle units (1 full water tile = 3). Every
## transfer debits the real volume somewhere else: nothing here creates or deletes water.
##
## Weight: the implement's dry weight is tracked separately from the stored water's mass
## (`water_mass_per_unit`, open in canon). There is no carry-weight system yet, so `total_weight()`
## is exposed for the inventory work to use; it does not slow Rascal down today.
##
## Spells will spend from here (Wakecraft is blocked on the current Power formula). Exact
## hydration-unit to medium-unit conversion and transfer costs are open in canon, so drink() takes
## medium units and the survival integration is left to that decision.

signal changed(units: int, capacity: int)

var capacity := 3
var units := 0
var dry_weight := 1.0
var water_mass_per_unit := 1.0
var potable := true


func _init(p_capacity: int = 3, p_units: int = 0) -> void:
	capacity = maxi(0, p_capacity)
	units = clampi(p_units, 0, capacity)


static func from_config(c: EnvironmentConfig) -> WaterReservoir:
	var r := WaterReservoir.new(c.reservoir_capacity_units, c.reservoir_start_units)
	r.dry_weight = c.implement_dry_weight
	r.water_mass_per_unit = c.water_mass_per_unit
	return r


func space() -> int:
	return capacity - units


func is_full() -> bool:
	return units >= capacity


func water_weight() -> float:
	return units * water_mass_per_unit


func total_weight() -> float:
	return dry_weight + water_weight()


## Draws as much as fits from the environment tile `cell` (deep pool, river supply, puddle).
## Returns the units moved.
func refill_from(env: TacticalEnvironment, cell: Vector2i) -> int:
	if space() <= 0:
		return 0
	var got := env.take_water(cell, space())
	if got > 0:
		units += got
		changed.emit(units, capacity)
	return got


## Pours `n` units out onto `cell` (they spread like any deposit). Returns the units poured.
func pour(env: TacticalEnvironment, cell: Vector2i, n: int) -> int:
	var k := mini(n, units)
	if k <= 0:
		return 0
	units -= k
	env.deposit_water(cell, k)
	changed.emit(units, capacity)
	return k


## Moves up to `n` units into `other` (another container or implement). Returns the units moved.
func transfer_to(other: WaterReservoir, n: int) -> int:
	var k := mini(mini(n, units), other.space())
	if k <= 0:
		return 0
	units -= k
	other.units += k
	changed.emit(units, capacity)
	other.changed.emit(other.units, other.capacity)
	return k


## Removes up to `n` units for drinking or a spell's medium. Returns the units removed (the caller
## turns them into hydration or medium).
func spend(n: int) -> int:
	var k := mini(n, units)
	if k <= 0:
		return 0
	units -= k
	changed.emit(units, capacity)
	return k


## Drinking (potable): same as spend; separate name so callers say what they mean.
func drink(n: int) -> int:
	return spend(n) if potable else 0


## Refills from every deep-water or river tile along `path` (walking through refills; approved).
## Returns the units gained.
func refill_along(env: TacticalEnvironment, path: Array) -> int:
	var got := 0
	for c in path:
		if space() <= 0:
			break
		if env.is_deep(c):
			got += refill_from(env, c)
	return got
