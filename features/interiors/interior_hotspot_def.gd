class_name InteriorHotspotDef
extends Resource
## One clickable object in an illustrated interior (a station, the bed, a chest, a door). Its
## shape is a full-canvas grayscale mask painted over the background art (255 inside, 0 outside,
## antialiased edge), plus the signed distance map derived from that mask, one pair per art
## variant (day, night...). No visible button box: the mask is the hit region and the glow.
##
## Masks and distance maps follow the art pack's coordinate contract: same canvas as the art,
## top-left origin, no trim. Distance maps: 8-bit, 128 at the boundary, positive inside,
## +-`InteriorDef.sdf_range_px` source pixels over 127 levels, linear data.

## Stable id the screen routes on (&"smelting", &"bed", &"exit"...).
@export var id: StringName
## Shown in the hover caption and read by screen readers / keyboard focus.
@export var label: String = ""
## Short line under the caption: what happens on click.
@export var hint: String = ""
## Keyboard / controller focus order (Tab, arrows). Lower first.
@export var focus_order: int = 0
## Variant id (&"day", &"night") -> mask PNG path.
@export var masks: Dictionary = {}
## Variant id -> signed distance PNG path.
@export var sdfs: Dictionary = {}
## Variant id -> signed distance PNG of the object's whole painted silhouette, including the
## parts hidden behind props in front of it (the chest behind the sack, the furnace behind the
## coal bucket and shovel). The glow follows this outline; clicks still follow `sdfs`. Empty:
## the glow uses `sdfs`.
@export var glow_sdfs: Dictionary = {}
## True: the glow is drawn over the layers painted in front of the object, so its outline shows
## where the object passes behind them (Stalker, 2026-12-17: the chest's glow behind the coal and
## the sack, the furnace's behind the coal and shovel). False: those layers hide it.
@export var glow_through := false


func mask_path(variant: StringName) -> String:
	return masks.get(variant, masks.get(&"day", ""))


func sdf_path(variant: StringName) -> String:
	return sdfs.get(variant, sdfs.get(&"day", ""))


## The distance map the glow draws from (the whole silhouette when there is one).
func glow_sdf_path(variant: StringName) -> String:
	if glow_sdfs.is_empty():
		return sdf_path(variant)
	return glow_sdfs.get(variant, glow_sdfs.get(&"day", ""))
