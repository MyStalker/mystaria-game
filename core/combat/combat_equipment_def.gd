class_name CombatEquipmentDef
extends Resource
## One piece of combat equipment for the vertical slice benchmark. `base_rating` is the Grade B
## rating; the grade multiplier (C/B/A/S 0.75/1/1.25/1.5) applies to it. `rating_override` >= 0
## replaces the graded value (the exceptional starting equipment: sword WR 12, armor AR 4).

enum Kind { WEAPON, ARMOR }

@export var id: StringName
@export var display_name: String = ""
@export var kind: Kind = Kind.WEAPON
@export var base_rating: int = 0
@export var grade: StringName = &"B"
@export var rating_override: int = -1
## Weapon mode: &"slashing" / &"blunt" / &"piercing". Reference sword: slashing, AP 0.
@export var form: StringName = &"slashing"
@export var ap: int = 0
@export var reach_tiles: int = 1

## On-hit status buildup (weapons): status id (StatusCatalog) and buildup as a fraction of the
## hit's raw damage. The ice sword: &"freeze", 1.0 (frost buildup equal to its damage).
@export var hit_status: StringName = &""
@export var hit_status_ratio: float = 0.0


func rating() -> int:
	if rating_override >= 0:
		return rating_override
	return CombatRules.graded_rating(base_rating, grade)
