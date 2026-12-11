class_name InventoryConfig
extends Resource
## Tunable inventory values (prototype, not balance). Edit res://data/config/inventory.tres.
## docs/TUNING.md explains every value in plain words.

## Slots in Rascal's pack. Each slot holds one kind of item up to that item's stack size.
@export_range(1, 60) var pack_slots: int = 12
## Weightless Shimmer slots. GAME_VISION.md settles the starting number at three.
@export_range(0, 12) var shimmer_slots: int = 3
