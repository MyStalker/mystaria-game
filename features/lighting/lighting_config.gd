class_name LightingConfig
extends Resource
## Tunables for live lighting: which maps use it, whether sight needs light, the ambient level and
## actor shadows. Edit res://data/config/lighting.tres in the inspector.

## Map kinds that use live lighting (light field, carried lantern, actor shadows).
@export var enabled_kinds: Array[StringName] = [&"underground"]
## A cell must be lit (by any light, his own lantern included) for Rascal to see it. His own cell
## is always seen. Off: sight is line of sight alone, as before.
@export var sight_needs_light: bool = true
## An enemy notices or keeps track of Rascal only while his cell is lit.
@export var enemies_need_light: bool = true
## Darkness the lights add to (CanvasModulate). The HUD is not affected.
@export var ambient: Color = Color(0.56, 0.54, 0.62)
## Actors in group &"casts_shadow" cast soft shadows away from each light that reaches them.
@export var actor_shadows: bool = true

@export_group("Enemy lanterns")
## Every enemy carries a lantern. Its reach and brightness as a share of Rascal's oil lantern
## (Stalker, 2026-12-15: "slightly less light").
@export var enemy_lantern_ratio: float = 0.85

@export_group("Lamps")
## Standing lamps are scattered until the fixed lights (wall torches, the exit lantern and these
## lamps) reach this share of the map's open floor (Stalker: "about 1/4th of the map lit").
@export var lamp_coverage: float = 0.25
## Never more lamps than this on one map (a safety cap).
@export var lamp_max: int = 40
## A new lamp must light at least this share of fresh floor (cells no other fixed light reaches),
## so lamps spread out instead of piling up in one room.
@export var lamp_min_fresh_share: float = 0.5
## Keep lamps this many tiles (Chebyshev) away from the spawn and the exit ladder.
@export var lamp_clear_tiles: int = 2
## Hit points of a lamp (Stalker: 10).
@export var lamp_hp: int = 10
## Defense an attack roll has to meet to hit a lamp (PROVISIONAL: a still object, easy to hit).
@export var lamp_defense: int = 5

@export_group("Fire")
## A broken lamp sets its tile and every adjacent tile (8 neighbours) on fire, and everyone in
## that area takes this much fire damage once (Stalker: 50).
@export var lamp_burst_damage: int = 50
## Fire buildup on a combatant whose move goes through a burning tile, once per turn (Stalker: 50).
@export var fire_buildup: int = 50
## Fire on an underground stone floor burns out after this many seconds out of combat (Stalker: 18).
@export var fire_seconds: float = 18.0
## ... or this many seconds of combat time in combat (Stalker: 6, one 6-second round).
@export var fire_combat_seconds: float = 6.0
## How far a burning tile lights, in tiles.
@export var fire_light_radius_tiles: float = 2.5
