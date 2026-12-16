class_name HeroTraining
extends RefCounted
## The Training Point (TP) purchases the game offers, with their rank prices and per-rank effects.
##
##   Mana Capacity  +5 maximum MP per rank, ranks 1-20, 2/3/4/5 TP per rank in bands of five.
##                  Codex public/players/training.md "Mana Capacity training";
##                  01_World_and_Shimmer.md Nov 26 "AUTHOR APPROVED: Mana Capacity training".
##   Agility        +1 Agility per rank (direct defense, Reflex, initiative), no rank cap.
##                  Price: 2 TP per rank for ranks 1-4, then 8/14/22/32/44/58/74 per rank for each
##                  following pair, continuing as C(2r-5)+C(2r-4). Codex training.md "Attribute
##                  contributions to Accuracy and Agility"; 22_Combat Dec 12 "Accuracy and Agility
##                  prices"; per-rank +1 from 22_Combat Nov 23 "Approved evasion experiment", which
##                  the Nov 27 unification turned into Agility training.
##
## Accuracy, HP, Armor and Physical Damage follow "Level-up training - approved game prototype
## (Morrie, 2026-12-16)", which Stalker approved for the digital playtest (not a tabletop canon
## edit). C(r) = 2 + b(b+3)/2 with b = floor((r-1)/4): 2/4/7/11/16/22 TP per rank in bands of four.
##   Accuracy       Agility's price ladder; +1 on attack checks per rank (and +1 Poise, which the
##                  game does not model yet). Added once, separately from the attribute bonus.
##   HP             1 TP for ranks 1-4, 2 for 5-8, then C(r). +8.5 maximum HP per rank at L1, linear
##                  to +25.5 at L25, flat after. Purchased HP is capped at
##                  floor(1.5 x natural HP + k(L) x allocated Skill), k 0 through L25, 1 at L50 and
##                  L75, 1.5 at L100. A partly effective rank is allowed; a rank that adds nothing
##                  is refused (HeroSheet.plan_error).
##   Armor          C(r). +3/5/8/12/14/17 AR per rank at L1/5/10/25/50/100, linear between.
##   Damage         C(r). +min(12, 4 + (L-1)) raw physical damage per rank, before mitigation. Does
##                  not raise AP or status buildup.
## Owned ranks use the current level's benefit; totals are rounded down once, not per rank.
## Movement and other statistics are not defined yet.
##
## Purchases are priced per rank ("the price belongs to the next rank you are buying"). Pure rules:
## no state; HeroSheet keeps the owned ranks.

const MANA_CAPACITY := &"mana_capacity"
const AGILITY := &"agility"
const ACCURACY := &"accuracy"
const HP := &"hp"
const ARMOR := &"armor"
const DAMAGE := &"damage"
## In the order the Level Up page lists them.
const OPTIONS := [MANA_CAPACITY, AGILITY, ACCURACY, HP, ARMOR, DAMAGE]
const MANA_PER_RANK := 5
const MANA_MAX_RANKS := 20
## Physical Damage per-rank ceiling (reached at level 9).
const DAMAGE_MAX_PER_RANK := 12
## Armor per rank by character level, interpolated linearly, flat past the last anchor.
const ARMOR_ANCHORS := [[1, 3.0], [5, 5.0], [10, 8.0], [25, 12.0], [50, 14.0], [100, 17.0]]
## HP per rank by character level.
const HP_ANCHORS := [[1, 8.5], [25, 25.5]]
## Extra purchased-HP allowance per allocated Skill point, k(L).
const HP_SKILL_ANCHORS := [[25, 0.0], [50, 1.0], [75, 1.0], [100, 1.5]]
## Purchased HP may reach this share of natural HP (before the Skill allowance).
const HP_CAP_SHARE := 1.5


static func label(id: StringName) -> String:
	return {MANA_CAPACITY: "Mana Capacity", AGILITY: "Agility", ACCURACY: "Accuracy", HP: "Health",
		ARMOR: "Armor", DAMAGE: "Damage"}.get(id, String(id))


## One line on what a rank gives (at `level` for the options that grow with level).
static func effect_text(id: StringName, level: int = 1) -> String:
	match id:
		MANA_CAPACITY: return "+%d maximum mana per rank, up to %d ranks" % [MANA_PER_RANK, MANA_MAX_RANKS]
		AGILITY: return "+1 Agility per rank: defense, Reflex and initiative"
		ACCURACY: return "+1 to every attack roll per rank"
		HP: return "+%s maximum health per rank at level %d, more as you level" % [_fmt(hp_per_rank(level)), level]
		ARMOR: return "+%s armor per rank at level %d, more as you level" % [_fmt(armor_per_rank(level)), level]
		DAMAGE: return "+%s weapon damage per rank at level %d, up to +%d" % [_fmt(damage_per_rank(level)), level, DAMAGE_MAX_PER_RANK]
	return ""


## Maximum HP one HP rank gives at `level` (+8.5 at L1 to +25.5 at L25 and after).
static func hp_per_rank(level: int) -> float:
	return _curve(HP_ANCHORS, level)


## AR one Armor rank gives at `level`.
static func armor_per_rank(level: int) -> float:
	return _curve(ARMOR_ANCHORS, level)


## Raw physical damage one Damage rank gives at `level`: min(12, 4 + (L - 1)).
static func damage_per_rank(level: int) -> float:
	return float(mini(DAMAGE_MAX_PER_RANK, 4 + maxi(1, level) - 1))


## k(L): extra purchased-HP allowance per allocated Skill point (0 through level 25).
static func hp_skill_allowance(level: int) -> float:
	return _curve(HP_SKILL_ANCHORS, level)


## Most HP purchases can add: floor(1.5 x natural HP + k(L) x allocated Skill).
static func hp_ceiling(natural_hp: int, level: int, allocated_skill: int) -> int:
	return floori(HP_CAP_SHARE * natural_hp + hp_skill_allowance(level) * maxi(0, allocated_skill) + 0.000001)


## HP that `ranks` HP ranks actually add at `level`: rank benefit x ranks, capped, rounded down once.
static func trained_hp(ranks: int, level: int, natural_hp: int, allocated_skill: int) -> int:
	var nominal := hp_per_rank(level) * maxi(0, ranks)
	return floori(minf(nominal, float(hp_ceiling(natural_hp, level, allocated_skill))) + 0.000001)


## AR that `ranks` Armor ranks add at `level` (rounded down once).
static func trained_armor(ranks: int, level: int) -> int:
	return floori(armor_per_rank(level) * maxi(0, ranks) + 0.000001)


## Raw damage that `ranks` Damage ranks add at `level`.
static func trained_damage(ranks: int, level: int) -> int:
	return floori(damage_per_rank(level) * maxi(0, ranks) + 0.000001)


## Linear interpolation over [[level, value], ...], flat outside the anchors.
static func _curve(anchors: Array, level: int) -> float:
	var lv := float(level)
	if lv <= float(anchors[0][0]):
		return float(anchors[0][1])
	for i in range(1, anchors.size()):
		var a: Array = anchors[i - 1]
		var b: Array = anchors[i]
		if lv <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (lv - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(anchors[-1][1])


static func _fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else ("%.2f" % v).rstrip("0").rstrip(".")


## Highest rank that can be owned (-1: no cap).
static func max_ranks(id: StringName) -> int:
	return MANA_MAX_RANKS if id == MANA_CAPACITY else -1


## TP price of buying rank `rank` (1-based). -1 when the rank cannot be bought.
static func rank_cost(id: StringName, rank: int) -> int:
	if rank < 1:
		return -1
	match id:
		MANA_CAPACITY:
			if rank > MANA_MAX_RANKS:
				return -1
			return 2 + (rank - 1) / 5
		AGILITY, ACCURACY:
			if rank <= 4:
				return 2
			return _original_ladder(2 * rank - 5) + _original_ladder(2 * rank - 4)
		HP:
			if rank <= 4:
				return 1
			if rank <= 8:
				return 2
			return _original_ladder(rank)
		ARMOR, DAMAGE:
			return _original_ladder(rank)
	return -1


## TP to go from `from_rank` owned ranks to `to_rank` (0 when to <= from, -1 when impossible).
static func cost_between(id: StringName, from_rank: int, to_rank: int) -> int:
	var total := 0
	for r in range(from_rank + 1, to_rank + 1):
		var c := rank_cost(id, r)
		if c < 0:
			return -1
		total += c
	return total


## TP spent on `ranks` of every option ({id: ranks}).
static func total_cost(ranks: Dictionary) -> int:
	var total := 0
	for id: StringName in ranks:
		total += maxi(0, cost_between(id, 0, int(ranks[id])))
	return total


## The original four-rank price ladder C(n) = 2 + b(b+3)/2, b = floor((n-1)/4) (Codex 22 Nov 23).
static func _original_ladder(n: int) -> int:
	var b := (n - 1) / 4
	return 2 + b * (b + 3) / 2
