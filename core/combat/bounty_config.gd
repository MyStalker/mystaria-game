class_name BountyConfig
extends Resource
## Bounty and capture tunables (Milestone 2). Values marked PROVISIONAL are implementation choices
## where the design is open (INTRODUCTORY_QUEST_DESIGN.md "proposals still requiring approval").

## Sequential contracts, in order.
@export var contracts: Array[ContractDef] = []
## Approved: Rascal begins with one rope.
@export var starting_ropes: int = 1
## PROVISIONAL (pending proposal "two additional ropes on accepting contract").
@export var ropes_on_contract_accept: int = 2
## PROVISIONAL: Vespera hands the restraints back on delivery (no punitive logistics assumed).
@export var ropes_returned_on_delivery: bool = true
## PROVISIONAL: the first contract is already accepted at the start (the intro has Rascal take
## Vespera's contract before the first expedition; the town scene is not built yet).
@export var first_contract_preaccepted: bool = true
## The three unique Kharak leaders (TACTICAL_COMBAT_DESIGN: exactly three persistent identities).
@export var unique_kharak_ids: Array[StringName] = [&"kharak_tunnel", &"kharak_river", &"kharak_collapse"]
@export var unique_kharak_names: PackedStringArray = ["Tunnel Kharak", "River Kharak", "Collapse Kharak"]
