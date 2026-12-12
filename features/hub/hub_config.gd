class_name HubConfig
extends Resource
## Tunable test hub values (prototype, not balance). Edit res://data/config/hub.tres.
## docs/TUNING.md explains every value in plain words.

## How close Rascal must stand to a station to use it, in tiles.
@export var use_range_tiles: float = 1.4
## Wooden supports handed out per visit to the timber pile.
@export var supports_per_visit: int = 5
## Camera zoom steps applied on arriving in the hub (-1 = one step further out than a cave, so the
## whole room fits on screen). The mouse wheel still zooms.
@export var zoom_steps_on_arrival: int = -1
## Put a ladder back to the hub at the entrance of every cave. Off: the only ways out are the exit
## door at the far end and the debug keys.
@export var ladder_at_cave_entrance: bool = true
