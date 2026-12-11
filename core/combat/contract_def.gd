class_name ContractDef
extends Resource
## One of Dame Vespera's sequential bounty contracts (COMMERCE_DESIGN.md, PROGRESSION_RECOVERY_DESIGN.md).
## Approved: 3 runts 75 silver / 4 XP, 3 miners 120 / 8, 3 hunters 180 / 14, 3 unique Kharak
## leaders 300 / 20. Contract XP is awarded once, separately from per-individual enemy XP.

@export var id: StringName
@export var title: String = ""
## EnemyDef id whose live captives count toward this contract.
@export var target_enemy: StringName
@export var required: int = 3
@export var silver: int = 0
@export var xp: int = 0
