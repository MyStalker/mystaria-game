class_name EnvironmentConfig
extends Resource
## Tunables for the layered battlefield environment (Assignment 002 Milestone 3, non-spell part).
## Approved values come from TACTICAL_COMBAT_DESIGN.md "Environmental simulation" and the Codex
## Wakecraft medium ladder (35_Magical_Media_and_Contests.md, Nov 18). Values marked PROVISIONAL are
## implementation choices where the sources are silent; change them here, not in code.
## Plain-words guide: docs/ENVIRONMENT_TUNING.md.

@export_group("Time")
## Seconds of overworld time per tactical round (Codex: one combat round is about 6 seconds).
@export var seconds_per_round: float = 6.0

@export_group("Water")
## Medium units in one full concentrated water tile (Codex Nov 18: one tile = three puddles).
## Every water quantity in the game is counted in puddle units: 1 puddle = 1 unit.
@export var units_per_full_tile: int = 3
## Approved: a river supplies this many units per tile, refreshed every round.
@export var river_supply_per_tile: int = 3
## PROVISIONAL: units a deep-water tile holds that can be drawn (a finite pool, not a river).
@export var deep_water_units: int = 3
## PROVISIONAL: how far (tiles) excess water may spread from where it was deposited. Water that
## finds no dry open tile within this distance pools as deep water on the deposit tile (never lost).
@export var spread_max_tiles: int = 12

@export_group("Ice")
## Approved: ice is difficult terrain (entering costs 2 movement).
@export var ice_is_difficult: bool = true
## Approved: deep water (and rivers) are difficult terrain.
@export var deep_water_is_difficult: bool = true
## Approved spell area: all ice within this many feet turns to water (spell plug-in helper).
@export var ice_melt_radius_feet: float = 30.0

@export_group("Atmosphere")
## Approved: one puddle makes this many steam tiles (initially a 3x3 square).
@export var steam_tiles_per_unit: int = 9
## Approved: steam lasts one minute (10 rounds of 6 s).
@export var steam_seconds: float = 60.0
## PROVISIONAL: smoke lifetime (Codex: "smoke lifetime remains to be set").
@export var smoke_seconds: float = 60.0
## Approved: Attack penalty per steam tile along a sightline.
@export var steam_penalty_per_tile: int = 1
## Approved: Attack penalty per smoke tile along a sightline.
@export var smoke_penalty_per_tile: int = 2
## Approved: combined concealment at or beyond this many points blocks direct vision.
@export var vision_block_threshold: int = 10
## PROVISIONAL: the observer's own tile counts toward the sightline (off = only tiles between
## plus the target's tile).
@export var count_observer_tile: bool = false

@export_group("Reservoir")
## PROVISIONAL: units the default untuned implement's reservoir holds (one full water tile).
@export var reservoir_capacity_units: int = 3
## PROVISIONAL: units Rascal's reservoir starts each expedition with.
@export var reservoir_start_units: int = 0
## PROVISIONAL: implement dry weight (kg), tracked separately from stored water mass.
@export var implement_dry_weight: float = 1.0
## OPEN in canon (exact water volume per tile): mass (kg) per puddle unit, for hauling weight.
@export var water_mass_per_unit: float = 1.0
## Approved: walking through deep water or a river refills the reservoir.
@export var refill_on_walk: bool = true
