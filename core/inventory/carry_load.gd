class_name CarryLoad
extends RefCounted
## What Rascal is hauling and how much he can haul (INVENTORY_DESIGN.md): the pack's weight plus
## every tool he carries (equipped tools count, per the design), never the Shimmer. Capacity
## comes from his attributes; the share of it in use gives the encumbrance tier. Pure numbers:
## InventoryFeature applies the tier to movement and HUD widgets display it.

enum Tier { COMFORTABLE, BURDENED, OVERLOADED, STRAINING, IMMOBILE }

const TIER_NAMES := ["Comfortable", "Burdened", "Overloaded", "Straining", "Too heavy"]
const TIER_EFFECTS := [
	"No penalty.",
	"Sprinting uses more of the reserve.",
	"Slower, and no sprinting.",
	"Very slow, and no sprinting.",
	"Very slow, and you can't pick anything else up. Drop or store something.",
]

var config: InventoryConfig
var inventory: Inventory
var tools: ToolBelt
## Capacity in lb (from attributes); set by refresh_capacity() or directly in tests.
var capacity := 100.0


func _init(p_inventory: Inventory = null, p_tools: ToolBelt = null, p_config: InventoryConfig = null) -> void:
	inventory = p_inventory
	tools = p_tools
	config = p_config if p_config != null else load(Inventory.CONFIG_PATH)
	refresh_capacity()


## Capacity for a hero's attributes: 20 lb per STR and END, 10 lb per DEX and INT (tunable).
static func capacity_for(hero: HeroSheet, cfg: InventoryConfig) -> float:
	if hero == null:
		return 100.0
	return cfg.str_end_lb * (hero.str_attr + hero.end_attr) + cfg.dex_int_lb * (hero.dex_attr + hero.int_attr) + cfg.bonus_lb


func refresh_capacity(hero: HeroSheet = null) -> void:
	capacity = maxf(capacity_for(hero if hero != null else HeroSheet.get_persistent(), config), 1.0)


## Weight of the carried tools (the held one, the rest of the belt and the off hand).
func tools_weight() -> float:
	var total := 0.0
	if tools != null:
		for t in tools.tools:
			total += t.def.weight
		if tools.off_hand != null:
			total += tools.off_hand.weight
	return total


func pack_weight() -> float:
	return inventory.weight() if inventory != null else 0.0


## Total hauled weight in lb.
func carried() -> float:
	return pack_weight() + tools_weight()


func share(weight: float = -1.0) -> float:
	return (carried() if weight < 0.0 else weight) / capacity


## The weight at which each tier starts (index by Tier; COMFORTABLE starts at 0).
func thresholds() -> Array[float]:
	return [0.0, config.comfortable_share * capacity, config.burdened_share * capacity,
			config.overloaded_share * capacity, config.straining_share * capacity]


func tier(weight: float = -1.0) -> Tier:
	return tier_for_share(share(weight), config)


static func tier_for_share(s: float, cfg: InventoryConfig) -> Tier:
	if s <= cfg.comfortable_share:
		return Tier.COMFORTABLE
	if s <= cfg.burdened_share:
		return Tier.BURDENED
	if s <= cfg.overloaded_share:
		return Tier.OVERLOADED
	if s <= cfg.straining_share:
		return Tier.STRAINING
	return Tier.IMMOBILE


func speed_multiplier(t: Tier = tier()) -> float:
	match t:
		Tier.OVERLOADED:
			return config.overloaded_speed
		Tier.STRAINING, Tier.IMMOBILE:
			return config.straining_speed
	return 1.0


func sprint_allowed(t: Tier = tier()) -> bool:
	return t <= Tier.BURDENED


func sprint_cost_multiplier(t: Tier = tier()) -> float:
	return config.burdened_sprint_cost if t == Tier.BURDENED else 1.0


## Weight limit for voluntary collection: the start of the "too heavy" tier, less what the tools
## weigh (the pack only knows its own weight).
func collect_limit_for_pack() -> float:
	return config.straining_share * capacity - tools_weight()


static func format_lb(w: float) -> String:
	var r := snappedf(w, 0.1)
	return ("%d" % int(r) if is_equal_approx(r, roundf(r)) else "%.1f" % r) + " lb"
