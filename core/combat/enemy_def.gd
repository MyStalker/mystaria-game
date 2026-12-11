class_name EnemyDef
extends Resource
## Fixed NPC combat profile (approved vertical-slice balance, TACTICAL_COMBAT_DESIGN.md Dec 11).
## Not scaled to Rascal's level. Missing attributes, Poise, MR and special attacks are deliberately
## absent: do not infer them. One .tres per archetype in res://data/combat/enemies/.

@export var id: StringName
@export var display_name: String = ""
@export var level: int = 1
## Horde / Minion / Elite / Boss.
@export var role: StringName = &"Horde"
@export var max_hp: int = 1
## Raw normal hit of the listed ordinary attack.
@export var raw_hit: int = 0
@export var armor: int = 0
## Fixed AP of the listed ordinary attack only.
@export var ap: int = 0
## Listed Attack bonus, before commitment (Quick -2) and situational modifiers.
@export var attack_bonus: int = 0
@export var agility: int = 0
@export var max_mp: int = 0
## Ordinary movement in 5-ft tiles.
@export var move_tiles: int = 6
@export var xp: int = 0
## None of the four slice archetypes has Shimmer; the system supports it for later enemies.
@export var has_shimmer: bool = false
## Footprint edge in tiles (Kharak 2).
@export var footprint: int = 1
## Ordinary attack reach in tiles (Short reach 1).
@export var reach_tiles: int = 1
## Bosses are always excluded from Flow Mode.
@export var boss: bool = false
## PROVISIONAL presentation/perception values (not combat balance).
## Vision once aware (joins, hostile vision for End Combat).
@export var perception_tiles: float = 7.0
## While unaware: Rascal must stay within this range and in sight for `notice_seconds` to be noticed,
## so a quick approach can still land an ambush.
@export var notice_tiles: float = 3.0
@export var notice_seconds: float = 1.0
## Overworld approach speed once aware (tiles per second).
@export var overworld_speed_tiles: float = 3.0
@export var color: Color = Color(0.6, 0.5, 0.4)
