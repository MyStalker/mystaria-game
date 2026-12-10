class_name TerrainDef
extends Resource
## Data definition for one kind of terrain cell. One .tres per terrain in res://data/terrain/.
## Pure data: no rendering or gameplay logic lives here.

## Stable identifier used in code, saves and other definitions.
@export var id: StringName
@export var display_name: String = ""
## Solid cells block movement (and are what excavation removes).
@export var solid: bool = true
## Cells that block line of sight. Usually equal to `solid`.
@export var blocks_vision: bool = true
## False for boundary bedrock and open floor.
@export var excavatable: bool = true
## Work needed to break the cell. A tool with mining_power 1.0 needs ceil(hardness / power) strikes.
## Prototype values: soft earth 2, stone 4, ore rock 6, hard rock 8.
@export var hardness: float = 4.0
## Hardness category used by audio/visual feedback: "soft", "stone", "ore", "hard", "rubble", "none".
@export var impact_category: StringName = &"stone"
## Terrain this cell becomes when broken (normally the open floor).
@export var broken_into: StringName = &"floor"
## Item awarded when the cell is broken (null for none). Rubble must never award ore.
@export var drop_item: ItemDef
@export var drop_quantity: int = 0
## Detected by the prospector (ore-bearing terrain). Rubble and plain rock are never minerals.
@export var mineral: bool = false
## Mining profession XP awarded on break (prototype counter only).
@export var mining_xp: int = 0
## Placeholder colour used to generate tile art until illustrated tiles exist.
@export var placeholder_color: Color = Color.GRAY
## Optional illustrated texture (TILE_SIZE square). Overrides the placeholder colour when set.
@export var texture: Texture2D


func strikes_needed(mining_power: float) -> int:
	if not excavatable or mining_power <= 0.0:
		return -1
	return maxi(1, ceili(hardness / mining_power - 0.0001))
