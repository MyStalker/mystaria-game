class_name AlloyingMixDef
extends Resource
## One alloy the alloying minigame can mix: its ingredients and the proportions it wants.
## Lives inside data/config/crafting/alloying.tres (AlloyingConfig.mixes). A recipe's alloy step
## picks one with its `alloy` param ({"alloy": &"boughsteel"}); a new alloy is a new entry here,
## no code.

## Matches the `alloy` param of the recipe step (and, failing that, the recipe's material id).
@export var alloy: StringName = &""
## Shown in the title and on the review.
@export var display_name: String = ""
## Item id of each ingredient, in the order their bins stand above the crucible (left to right).
@export var ingredients: Array[StringName] = []
## Plain name of each ingredient for the bins and the ratio gauge.
@export var labels: Array[String] = []
## Placeholder colour of each ingredient's powder (replace with art later).
@export var colours: Array[Color] = []
## Parts of each ingredient in the target mix, by volume. 3 and 1 = 75% and 25%. Only the
## proportions matter, so 6 and 2 is the same mix.
@export var parts: PackedFloat32Array = PackedFloat32Array()
## Parts of each ingredient at each Quality tier, for the recipe book: entry 0 is Quality I,
## entry 1 Quality II and so on. An empty entry (or a missing one) is a tier whose recipe is not
## decided yet, and the book leaves it blank. Quality I falls back to `parts` (what the minigame
## scores against). Higher Qualities may later change the ingredients themselves
## (BLACKSMITHING_DESIGN.md); for now only the proportions of these ingredients can be listed.
@export var quality_parts: Array[PackedFloat32Array] = []


func kinds() -> int:
	return ingredients.size()


## Target share of each ingredient (sums to 1).
func target_shares() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total := 0.0
	for p in parts:
		total += maxf(p, 0.0)
	for i in kinds():
		var p := maxf(parts[i], 0.0) if i < parts.size() else 0.0
		out.append(p / total if total > 0.0 else 1.0 / maxi(kinds(), 1))
	return out


## Parts at Quality `quality` (1 = Quality I). Empty when that tier is not decided.
func parts_for_quality(quality: int) -> PackedFloat32Array:
	var i := quality - 1
	if i >= 0 and i < quality_parts.size() and quality_parts[i].size() > 0:
		return quality_parts[i]
	if quality == 1:
		return parts
	return PackedFloat32Array()


## Shares (summing to 1) of `p`, one per ingredient; empty if `p` is empty.
func shares_of(p: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if p.is_empty():
		return out
	var total := 0.0
	for v in p:
		total += maxf(v, 0.0)
	for i in kinds():
		var v := maxf(p[i], 0.0) if i < p.size() else 0.0
		out.append(v / total if total > 0.0 else 0.0)
	return out


func label(i: int) -> String:
	if i < labels.size() and labels[i] != "":
		return labels[i]
	return String(ingredients[i]).capitalize()


func colour(i: int) -> Color:
	if i < colours.size():
		return colours[i]
	return Color.from_hsv(float(i) / maxf(kinds(), 1.0), 0.5, 0.7)
