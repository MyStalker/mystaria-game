class_name CraftRecordsXpConfig
extends Resource
## Records, repetition, XP and levels (BLACKSMITHING_DESIGN.md sections 10 and 11).
## Edit res://data/config/crafting/records_xp.tres.

@export_group("Records")
## Records kept per item and step. The best grade and the cheapest at each grade are kept
## automatically; pinned records are never dropped.
@export var records_kept_per_step: int = 3
## A record cannot be repeated with a tool or station worse than the one it was set with.
@export var repeat_needs_equal_or_better_equipment: bool = true

@export_group("XP")
## Cumulative share of a step's XP paid at each grade. Reaching a grade pays its share minus
## what lower grades already paid.
@export_range(0.0, 1.0) var xp_share_c: float = 0.40
@export_range(0.0, 1.0) var xp_share_b: float = 0.60
@export_range(0.0, 1.0) var xp_share_a: float = 0.80
@export_range(0.0, 1.0) var xp_share_s: float = 1.00

@export_group("Levels")
## Share of a tier's total XP needed to reach the level that opens the next tier.
@export_range(0.0, 1.0) var tier_unlock_share: float = 0.90
## Levels a tier spans. 20: the slice's content is worth about 20 profession levels
## (PROGRESSION_RECOVERY_DESIGN.md), replacing the earlier 10 in BLACKSMITHING_DESIGN.md.
@export var levels_per_tier: int = 20
## Professions stop here.
@export var max_level: int = 300
## Tiers in order, by id. A recipe names its tier; a tier's total XP is the sum of its recipes'
## step XP values.
@export var tier_order: Array[StringName] = [&"boughsteel_basics"]
## Display names for the tiers above.
@export var tier_names: Dictionary[StringName, String] = {&"boughsteel_basics": "Boughsteel basics"}


func xp_share(grade: int) -> float:
	match grade:
		CraftGrade.S: return xp_share_s
		CraftGrade.A: return xp_share_a
		CraftGrade.B: return xp_share_b
		CraftGrade.C: return xp_share_c
	return 0.0


## XP a step worth `xp_value` has paid in total once `grade` has been reached by hand.
func xp_paid_at(xp_value: int, grade: int) -> int:
	return roundi(xp_value * xp_share(grade))
