class_name EnemyDef
extends Resource
## Fixed NPC combat profile (approved vertical-slice balance, TACTICAL_COMBAT_DESIGN.md Dec 11).
## Not scaled to Rascal's level. Missing attributes, Poise, MR and special attacks are deliberately
## absent: do not infer them. One .tres per archetype in res://data/combat/enemies/.

@export var id: StringName
@export var display_name: String = ""
## Initiative portrait asset id (res://assets/portraits/<id>.png). Empty uses the question-mark
## fallback until the character has art.
@export var portrait: StringName = &""
## Four-way body sprite set (res://assets/characters/<id>/char_<id>_<facing>.png). Empty means
## kobold_<id>.
@export var character_id: StringName = &""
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
## On-hit status of the listed ordinary attack: status id (StatusCatalog) and buildup as a fraction
## of the hit's raw damage. Runts carry frost (&"freeze", 1.0) FOR TESTING (Stalker, 2026-12-14).
@export var hit_status: StringName = &""
@export var hit_status_ratio: float = 0.0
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

@export_group("Behaviour (Milestone 2)")
## Tactical AI: &"swarm" (runt: surround, build Pressure), &"brawler" (miner, Kharak stats: close
## in, prefer Full Attack) or &"skirmisher" (hunter: keep distance, shoot).
@export var ai_profile: StringName = &"swarm"
## PROVISIONAL: range of the listed ordinary attack when it is a bow (tiles). 0 = melee only. The
## approved table gives the hunter's numbers but no range; this is an implementation value.
@export var ranged_range_tiles: int = 0
## Skirmishers try to stay at least this far from able foes (tiles).
@export var preferred_range_tiles: int = 0
## PROVISIONAL overworld arrow speed (tiles per second) and time between shots (seconds).
@export var arrow_speed_tiles: float = 14.0
@export var shot_interval_seconds: float = 1.8
## PROVISIONAL overworld sprint: speed multiplier, MP per tile sprinted, MP regained per second
## while not sprinting. Enemies stop sprinting at `sprint_stop_fraction` of max MP (approved: half)
## and start again at `sprint_resume_fraction`.
@export var sprint_speed_multiplier: float = 1.6
@export var sprint_mp_per_tile: float = 1.0
@export var mp_regen_per_second: float = 0.5
@export var sprint_stop_fraction: float = 0.5
@export var sprint_resume_fraction: float = 0.75
## Unique persistent individual (the three Kharak leaders). Unique ids retire once captured.
@export var unique: bool = false
