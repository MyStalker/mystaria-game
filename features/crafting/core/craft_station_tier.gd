class_name CraftStationTier
extends Resource
## One quality tier of the workshop: the forge Rascal has bought (C, B, A, S). The forge is one
## bought station that sets the tier of every station in the workshop. Listed in
## res://data/config/crafting/stations.tres.

@export var id: StringName
@export var display_name: String = ""
## Which tool grade this tier counts as (1 = C ... 4 = S) when a record asks for "equipment at
## least as good". It is also the grade of the forge you buy at the shop for this tier.
@export_range(1, 4) var like_grade: int = 1
## Work one action achieves with the station and its built-in parts (see grades.tres).
@export var power: float = 0.70
## How forgiving the station and its built-in parts are (see grades.tres).
@export var precision: float = 0.70
## Room for error the forge gives every minigame: 1.0 is the A forge (the tuning the slice was
## balanced on). Above 1 widens the forgiving zones (the smelting ideal and melting band, the
## hammer's sweet spot, the quench's green band, the casting spill margin); below 1 narrows them.
## Like every tool grade it never changes the best possible score.
@export var tolerance: float = 1.0
## Tier values minigames read by name, e.g. furnace_max_temperature, furnace_heat_loss_per_second.
@export var values: Dictionary[StringName, float] = {}
