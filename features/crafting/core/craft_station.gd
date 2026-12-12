class_name CraftStation
extends RefCounted
## One station standing in a workshop: a kind (its CraftStationDef), a tier, and whatever parts
## are fitted in its slots. Nothing here knows which station it is.

var def: CraftStationDef
## The forge tier: &"c", &"b", &"a" or &"s" (see stations.tres).
var tier_id: StringName
## Fitted parts: slot -> {"item_id": StringName, "grade": int}. A slot that is not listed holds
## the built-in part, which is as good as the station's tier.
var parts: Dictionary = {}
## Lasting state a minigame may keep on the station (oil left in the quench tank). It survives
## between crafts and belongs to whichever minigame wrote it.
var state: Dictionary = {}


func _init(p_def: CraftStationDef, p_tier_id: StringName) -> void:
	def = p_def
	tier_id = p_tier_id


func fit_part(slot: StringName, item_id: StringName, grade: int) -> void:
	parts[slot] = {"item_id": item_id, "grade": grade}


func remove_part(slot: StringName) -> void:
	parts.erase(slot)
