class_name SmeltingExtrasArt
extends RefCounted
## Morrie's smelting extras (10 smelt extras pack, Dec 17; assets/crafting/smelt_extras/
## ART_NOTES.md): crack overlays registered to the six coal bases, the charge's billet states in
## the crucible, the hammer's impact burst, the puff of a broken lump and of coal spilled off the
## shovel, the open stoking port on the furnace wall, and three painted guides (the hammer's aim
## ring, the too-heavy rim and the brush's stroke arrow). Presentation only; every caller keeps its
## drawn fallback when a file is missing.

const DIR := "res://assets/crafting/smelt_extras/"
## Crack overlay per crack stage (SmeltingView.crack_stage 1..3).
const CRACK_STAGES := ["", "light", "heavy", "split"]
## Billet states by how far the melt has gone: solid, slumping, a trace; then none.
const BILLET_STAGES := ["crucible_billet_solid", "crucible_billet_slump", "crucible_billet_trace"]
## The registered billet canvas inside the 1312x1199 crucible canvas (pack README).
const BILLET_CANVAS := Rect2(426, 140, 460, 265)
## Melt share where each billet state ends; past the last the billet is gone.
const BILLET_UNTIL := [0.34, 0.67, 0.97]
## The open stoking port on the furnace's lower left wall, in furnace master px: top-left and
## height (the pack's trial placement: (54, 1012), 143 source px tall).
const PORT_ORIGIN := Vector2(54, 1012)
const PORT_HEIGHT := 143.0
## Lifetimes (s) of the one-shot sprites: impact burst, ash puff, spill puff.
const IMPACT_LIFE := 0.28
const PUFF_LIFE := 0.7

static var _cache := {}


static func tex(stem: String) -> Texture2D:
	if not _cache.has(stem):
		var path := DIR + stem + ".png"
		_cache[stem] = load(path) if ResourceLoader.exists(path) else null
	return _cache[stem]


## The crack overlay registered to coal base `coal_id` (e.g. "smelt_coal_03") at `stage`, or null.
static func crack(coal_id: String, stage: int) -> Texture2D:
	if stage < 1 or stage > 3:
		return null
	return tex("%s_%s" % [coal_id, CRACK_STAGES[stage]])


## The billet state for a melt share 0..1, or "" once it has melted away.
static func billet_stem(melt: float) -> String:
	for i in BILLET_UNTIL.size():
		if melt < BILLET_UNTIL[i]:
			return BILLET_STAGES[i]
	return ""


## Stoking port texture and its rect in furnace master px, or [null, Rect2()].
static func port() -> Array:
	var t := tex("smelt_stoking_port_open")
	if t == null:
		return [null, Rect2()]
	var k := PORT_HEIGHT / t.get_height()
	return [t, Rect2(PORT_ORIGIN, t.get_size() * k)]
