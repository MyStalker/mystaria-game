class_name InteriorHitMap
extends RefCounted
## Which object the cursor means, for one art variant of an illustrated interior. Pure logic over
## the hotspot masks and distance maps (no nodes), so tests can drive it directly.
##
## Rules (art handoff, section "Integration requirements"):
##   - A direct hit on a mask wins. Where two masks touch, the one already lit keeps it.
##   - Otherwise the nearest outline within the activation radius, measured with the signed
##     distance map; past the map's range (64 source px) a coarse bounding box and then an exact
##     distance to the traced outline take over.
##   - Hysteresis: the lit object stays lit until a neighbour is clearly closer, or the cursor
##     leaves its radius by more than the hysteresis margin.
## Every distance here is in source (art) pixels; the view converts from logical pixels.

## Outline points are kept every this many source pixels (the far-range exact query only).
const CONTOUR_STEP := 3

var source_size := Vector2i.ZERO
var sdf_range: float = 64.0

var _ids: Array[StringName] = []
var _mask := {}     # id -> PackedByteArray, L8, source_size
var _sdf := {}      # id -> PackedByteArray, L8, source_size
var _bounds := {}   # id -> Rect2 (source px) around the inside
var _centre := {}   # id -> Vector2, the inside's centre of mass
var _contour := {}  # id -> PackedVector2Array (source px)


## Loads every hotspot's mask and distance map for `variant`.
static func load_variant(def: InteriorDef, variant: StringName) -> InteriorHitMap:
	var map := InteriorHitMap.new()
	map.source_size = def.source_size
	map.sdf_range = def.sdf_range_px
	for h in def.hotspots:
		var mask := _image(h.mask_path(variant))
		var sdf := _image(h.sdf_path(variant))
		if mask == null or sdf == null:
			push_warning("InteriorHitMap: %s has no mask or distance map for %s" % [h.id, variant])
			continue
		map.add(h.id, mask, sdf)
	return map


static func _image(path: String) -> Image:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_L8:
		img.convert(Image.FORMAT_L8)
	return img


func add(id: StringName, mask: Image, sdf: Image) -> void:
	if source_size == Vector2i.ZERO:
		source_size = mask.get_size()
	assert(mask.get_size() == source_size and sdf.get_size() == source_size, "masks must cover the whole canvas")
	_ids.append(id)
	_mask[id] = mask.get_data()
	_sdf[id] = sdf.get_data()
	_measure(id, mask)


func ids() -> Array[StringName]:
	return _ids.duplicate()


func has(id: StringName) -> bool:
	return _mask.has(id)


func bounds(id: StringName) -> Rect2:
	return _bounds.get(id, Rect2())


func centre(id: StringName) -> Vector2:
	return _centre.get(id, Vector2.ZERO)


## Mask coverage 0..1 at a source point (nearest pixel).
func coverage(id: StringName, p: Vector2) -> float:
	var data: PackedByteArray = _mask.get(id, PackedByteArray())
	var x := int(floor(p.x))
	var y := int(floor(p.y))
	if data.is_empty() or x < 0 or y < 0 or x >= source_size.x or y >= source_size.y:
		return 0.0
	return data[y * source_size.x + x] / 255.0


## True when the point is on the object (mask at least half covered).
func is_inside(id: StringName, p: Vector2) -> bool:
	return coverage(id, p) >= 0.5


## Signed distance to the object's outline at a source point: positive inside, negative outside.
## Within the map's range it comes from the distance map (bilinear); further out it is the exact
## distance to the traced outline, or -INF when even the bounding box is further than `reach`.
func signed_distance(id: StringName, p: Vector2, reach: float = INF) -> float:
	if not _sdf.has(id):
		return -INF
	var d := _sample_sdf(id, p)
	if d > -(sdf_range - 1.0):
		return d
	var box: Rect2 = _bounds[id]
	if _rect_distance(box, p) > reach:
		return -INF
	var best := INF
	for q in _contour[id]:
		best = minf(best, p.distance_squared_to(q))
	return -sqrt(best)


## The object the cursor means at source point `p`, or &"" for none. `eligible` limits the choice
## (empty = all); `current` is the object lit right now, for hysteresis.
func pick(p: Vector2, radius: float, current: StringName = &"", hysteresis: float = 0.0, eligible: Array = []) -> StringName:
	var inside: Array[StringName] = []
	var best := &""
	var best_d := INF
	var current_d := INF
	for id in _ids:
		if not eligible.is_empty() and not eligible.has(id):
			continue
		if is_inside(id, p):
			inside.append(id)
			continue
		var reach := radius + hysteresis
		var d := -signed_distance(id, p, reach)
		if id == current:
			current_d = d
		if d < best_d:
			best_d = d
			best = id
	# Direct hit wins; on a seam between two masks the lit one keeps it.
	if not inside.is_empty():
		if inside.has(current):
			return current
		var deepest := inside[0]
		var deepest_d := -INF
		for id in inside:
			var d := _sample_sdf(id, p)
			if d > deepest_d:
				deepest_d = d
				deepest = id
		return deepest
	# Near an outline: keep the lit one while it is still within reach and not clearly beaten.
	if current != &"" and current_d <= radius + hysteresis and current_d <= best_d + hysteresis:
		return current
	if best_d <= radius:
		return best
	return &""


## Next object in keyboard order after `from` (or the first), skipping ineligible ones.
static func cycle(order: Array[StringName], from: StringName, step: int, eligible: Array = []) -> StringName:
	var list := order.filter(func(id: StringName) -> bool: return eligible.is_empty() or eligible.has(id))
	if list.is_empty():
		return &""
	var i := list.find(from)
	if i < 0:
		return list[0] if step >= 0 else list[list.size() - 1]
	return list[posmod(i + step, list.size())]


# --- Internals ---------------------------------------------------------------------------------

func _sample_sdf(id: StringName, p: Vector2) -> float:
	var data: PackedByteArray = _sdf[id]
	var w := source_size.x
	var h := source_size.y
	var fx := clampf(p.x - 0.5, 0.0, w - 1.0)
	var fy := clampf(p.y - 0.5, 0.0, h - 1.0)
	var x0 := int(fx)
	var y0 := int(fy)
	var x1 := mini(x0 + 1, w - 1)
	var y1 := mini(y0 + 1, h - 1)
	var tx := fx - x0
	var ty := fy - y0
	var top := lerpf(data[y0 * w + x0], data[y0 * w + x1], tx)
	var bot := lerpf(data[y1 * w + x0], data[y1 * w + x1], tx)
	var v := lerpf(top, bot, ty)
	var d := (v - 128.0) * sdf_range / 127.0
	# Outside the canvas nothing is known beyond the edge; count the overshoot as distance.
	var over := Vector2(maxf(maxf(-p.x, p.x - w), 0.0), maxf(maxf(-p.y, p.y - h), 0.0)).length()
	return d - over


static func _rect_distance(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dy := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return Vector2(dx, dy).length()


## Bounding box, centre and outline points, from a quarter-size copy of the mask so a whole
## canvas costs a fraction of a second in GDScript.
func _measure(id: StringName, mask: Image) -> void:
	var small := mask.duplicate() as Image
	var sw := maxi(source_size.x / CONTOUR_STEP, 1)
	var sh := maxi(source_size.y / CONTOUR_STEP, 1)
	small.resize(sw, sh, Image.INTERPOLATE_BILINEAR)
	var data := small.get_data()
	var kx := float(source_size.x) / sw
	var ky := float(source_size.y) / sh
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var sum := Vector2.ZERO
	var count := 0
	var contour := PackedVector2Array()
	for y in sh:
		var row := y * sw
		for x in sw:
			if data[row + x] < 128:
				continue
			var p := Vector2((x + 0.5) * kx, (y + 0.5) * ky)
			lo = lo.min(p)
			hi = hi.max(p)
			sum += p
			count += 1
			var edge := x == 0 or y == 0 or x == sw - 1 or y == sh - 1 \
					or data[row + x - 1] < 128 or data[row + x + 1] < 128 \
					or data[row - sw + x] < 128 or data[row + sw + x] < 128
			if edge:
				contour.append(p)
	if count == 0:
		_bounds[id] = Rect2()
		_centre[id] = Vector2.ZERO
		_contour[id] = PackedVector2Array()
		return
	_bounds[id] = Rect2(lo - Vector2(kx, ky), hi - lo + Vector2(kx, ky) * 2.0)
	_centre[id] = sum / count
	_contour[id] = contour
