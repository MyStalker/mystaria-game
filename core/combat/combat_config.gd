class_name CombatConfig
extends Resource
## Tactical combat tunables. Values marked PROVISIONAL are implementation choices where the Codex is
## silent or unconverted (see docs/COMBAT_M1_PLAN.md); change them here, not in code.

@export_group("Turn")
@export var actions_per_turn: int = 2
## Ordinary movement allowance (tiles) when a combatant has no profile of its own (Rascal: 30 ft).
@export var base_move_tiles: int = 6

@export_group("Opening")
## PROVISIONAL: the overworld swing resolves as this commitment (Quick = 1 action, -2).
@export var opening_attack_full: bool = false
## Stalker, 2026-12-11: an overworld attack that physically connects (sword swing reaching an
## enemy, an arrow touching a creature) always hits. The d20 still decides a natural 20 critical.
@export var overworld_attacks_always_hit: bool = true

@export_group("Movement")
## PROVISIONAL: terrain ids that are difficult (entering costs 2 tiles). Deep water/ice arrive later.
@export var difficult_terrain: Array[StringName] = []
## PROVISIONAL: hostile movement control contest (Technique was retired Nov 27 and the movement
## contest was not migrated). Off = leaving a hostile zone is free.
@export var zone_of_control: bool = true

@export_group("Defense")
## PROVISIONAL: Half/Full Parry bonus to defense (canon is "+1/+2 category", unconverted).
@export var half_parry_bonus: int = 2
@export var full_parry_bonus: int = 4

@export_group("Incapacitation")
@export var incapacitated_attack_penalty: int = -4
@export var incapacitated_damage_factor: float = 0.5
## Stalker, 2026-12-12: incapacitated targets (enemies, and Rascal should he ever be incapacitated
## rather than knocked out) are 20% easier to hit. On a d20 each point is 5%, so the defense target
## drops by 4 points: +20 percentage points of hit chance, still bounded by natural 1 / natural 20.
@export var incapacitated_defense_penalty: int = -4

@export_group("Statuses")
## Codex unified status engine (35, Nov 22): new same-status contact adds buildup and refreshes a
## three-round accumulation window. With no new contact for this many rounds the buildup expires and
## the status ends. PROVISIONAL: advanced Freeze also melts on this clock (canon: real ice melts
## "over many minutes", not fixed); without it two frozen sides could wait forever.
@export var status_window_rounds: int = 3
## Hero floor on effective status HP: max(current HP, this x max HP). Codex 35, Nov 22.
@export var hero_status_hp_floor: float = 0.25

@export_group("Ranged and capture (Milestone 2)")
## PROVISIONAL: a missed arrow flies on and the first creature in its path gets a fresh attack roll.
@export var stray_arrows: bool = true
## Actions to take a restraint out of the ordinary pack (INVENTORY_DESIGN: ordinary retrieval costs
## one action; Shimmer and eligible bandolier retrieval are free). The use itself costs 1 more.
@export var restraint_retrieval_actions: int = 1
## Ordinary underground expeditions get enemy groups chosen by the active contract (PROVISIONAL).
@export var spawn_enemies_in_expeditions: bool = true

@export_group("Cave-ins")
## PROVISIONAL natural hazard DC for the Reflex avoidance check (Codex: GM-set, no value).
@export var cave_in_hazard_dc: int = 12
## Approved calibration reference.
@export var cave_in_damage: int = 70

@export_group("Perception and disengagement")
## Hostile vision range (tiles) used for End Combat and joins when an enemy has no value.
@export var default_vision_tiles: float = 7.0
## Seconds disengaged enemies stay stunned in the overworld.
@export var disengage_stun_seconds: float = 0.5

@export_group("Presentation")
## Tiles per second for tactical movement animation (fast but readable).
@export var move_anim_tiles_per_second: float = 9.0
## Multiplies every combat animation duration (0.5 = twice as fast).
@export var animation_speed_scale: float = 1.0
