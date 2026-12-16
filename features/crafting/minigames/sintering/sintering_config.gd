class_name SinteringConfig
extends SmeltingConfig
## Every number the sintering minigame plays by (smithing expansion section 7, "Sintering"). The
## values live in res://data/config/crafting/sintering.tres; TUNING.md in this folder explains
## them.
##
## Sintering reuses the smelting furnace whole (the spec asks for the existing heating mechanics,
## not a new furnace): bellows, coal on the fire bed, ash, the lopsided-fire meter
## and the burn meter all work exactly as in smelting and are tuned by the inherited settings
## below (SmeltingConfig). What is different is here: the compacts are held in a band below
## melting until they have soaked long enough, and too long above it slumps them.
##
## Not here, because they belong to someone else:
##   - heat loss and the hottest the furnace can get: the furnace tier (stations.tres)
##   - par time and how many compacts go in: the recipe step (adamantite_billets.tres)
##   - stamina per pump, shovelful, sweep and hammer swing: stamina.tres (the same as smelting)

@export_group("Sintering")
## The draught's slow push on the temperature (inherited from smelting). Off: "I want sintering
## to have no drift for now" (Stalker, December 16). Turn on to bring smelting's draught back.
@export var draught: bool = false
## Lowest temperature at which the compacts sinter, with the A forge. Below it, nothing happens.
## The forge's tolerance widens or narrows the band around the ideal, as in smelting.
@export var sinter_band_min: float = 1300.0
## Above this the compacts start to slump (the slump meter fills; at burn_seconds_to_fail they
## are ruined).
@export var sinter_band_max: float = 1450.0
## The ideal sintering temperature (the gold zone is ideal_half_width either side of it).
@export var sinter_ideal: float = 1375.0
## Seconds of ideal-zone soaking each compact needs. The soak bar fills at this rate in the gold
## zone and more slowly towards the band edges (melt_rate_at_band_edge).
@export var soak_seconds_per_compact: float = 9.0
## The item counted from the step's inputs to size the soak (how many compacts are in the
## furnace).
@export var compact_item: StringName = &"tungsten_compact"
## Compacts assumed when the step's inputs do not say.
@export var default_compacts: int = 2
