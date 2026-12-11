class_name CraftTransmutationConfig
extends Resource
## Transmutation (BLACKSMITHING_DESIGN.md section 12). Unlocked later; off at the start.
## Edit res://data/config/crafting/transmutation.tres.

## Mana cost = the step's work units x this. A forge step (6 units) costs 18 mana.
@export var transmute_mana_per_work_unit: float = 3.0
## Text on the button.
@export var button_label: String = "Just fucking transmute it"
## Operations whose transmutation ability Rascal knows from the start. Empty for the slice: the
## abilities are learned later. The test workshop has a switch that unlocks all of them.
@export var unlocked_at_start: Array[StringName] = []
