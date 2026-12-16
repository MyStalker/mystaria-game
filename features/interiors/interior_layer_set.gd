class_name InteriorLayerSet
extends Resource
## The layers of one variant (day, night) of a layered interior, bottom to top. See InteriorLayer.

@export var layers: Array[InteriorLayer] = []


## Index of the layer that paints `hotspot_id`, or -1.
func index_of_hotspot(hotspot_id: StringName) -> int:
	if hotspot_id == &"":
		return -1
	for i in layers.size():
		if layers[i].hotspot == hotspot_id:
			return i
	return -1
