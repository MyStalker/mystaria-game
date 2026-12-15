class_name SmeltingFxTuning
extends Resource
## Visual tuning for the smelting forge VFX (SmeltingFx): counts, sizes, timings. Presentation
## only: nothing here touches heat, fuel, ash, stamina, scores or input. Lengths are firebox units
## (the fire bed is 100 wide), times are minigame seconds. Brief: docs/SMELTING_FORGE_VFX_HANDOFF.md.

## Below this furnace temperature (degrees) the bed reads as cold: no flames at all.
@export var cold_temperature: float = 800.0
## Per-coal heat below which a coal only smoulders (glow and a rare ember, no flame).
@export var smoulder_heat: float = 0.18
## Seconds a newly dropped coal takes to catch (visual ramp only).
@export var ignite_seconds: float = 0.9
## Seconds a used-up coal's glow and flames take to fade.
@export var fade_seconds: float = 0.8

@export_group("Coal flames")
@export var flame_rate_min: float = 5.0
@export var flame_rate_max: float = 11.0
@export var flame_max_per_coal: int = 4
@export var flame_life_min: float = 0.45
@export var flame_life_max: float = 0.85
## Flame height as a multiple of the coal's radius, at low and full heat.
@export var flame_height_low: float = 1.0
@export var flame_height_high: float = 2.1
@export var flame_rise_speed: float = 6.0

@export_group("Shared flames")
@export var shared_count: int = 3
## Height as a share of the fire bed's height, at full vigour.
@export var shared_height: float = 0.42
@export var shared_alpha: float = 0.5
## Gaps narrower than this between coal groups get no shared flame.
@export var shared_min_gap: float = 6.0

@export_group("Embers, smoke, glow")
@export var ember_cap: int = 36
@export var ember_rate_per_coal: float = 0.35
@export var pump_embers: int = 8
@export var smoke_cap: int = 10
@export var smoke_rate: float = 0.7
@export var glow_alpha: float = 0.42

@export_group("Bellows pump")
## How long the gust streak shows (the handoff's provisional 0.3 s, tuned to the 0.35 s stroke).
@export var gust_seconds: float = 0.35
## Rightward push given to particles at the peak of a pump (units per second).
@export var wind_push: float = 34.0
## How fast the airflow impulse dies away (per second, exponential).
@export var wind_recovery: float = 2.6

@export_group("Reduced effects")
@export var reduced_flame_max_per_coal: int = 1
