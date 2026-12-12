class_name CraftStationTier
extends Resource
## One quality tier of workshop stations (Low, High; a middle tier is one more entry). Listed in
## res://data/config/crafting/stations.tres.

@export var id: StringName
@export var display_name: String = ""
## Which tool grade this tier counts as (1 = C ... 4 = S) when a record asks for "equipment at
## least as good". Low is like C, High is like S.
@export_range(1, 4) var like_grade: int = 1
## Work one action achieves with the station and its built-in parts (see grades.tres).
@export var power: float = 0.70
## How forgiving the station and its built-in parts are (see grades.tres).
@export var precision: float = 0.70
## Tier values minigames read by name, e.g. furnace_max_temperature, furnace_heat_loss_per_second.
@export var values: Dictionary[StringName, float] = {}
