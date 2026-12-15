class_name HeroTraining
extends RefCounted
## The Training Point (TP) purchases the game offers, with their rank prices and per-rank effects.
## Only statistics whose price ladder and per-rank benefit the Codex gives exactly are here:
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
## Left out (no exact Codex price or effect yet): Accuracy (price ladder given, per-rank benefit not
## stated), HP (benefit given, price ladder UNRESOLVED), Armor (benefit given, price UNRESOLVED),
## Damage (schedule and price UNRESOLVED), Movement and others (not defined).
##
## Purchases are priced per rank ("the price belongs to the next rank you are buying"). Pure rules:
## no state; HeroSheet keeps the owned ranks.

const MANA_CAPACITY := &"mana_capacity"
const AGILITY := &"agility"
## In the order the Level Up page lists them.
const OPTIONS := [MANA_CAPACITY, AGILITY]
const MANA_PER_RANK := 5
const MANA_MAX_RANKS := 20


static func label(id: StringName) -> String:
	return {MANA_CAPACITY: "Mana Capacity", AGILITY: "Agility"}.get(id, String(id))


## One line on what a rank gives.
static func effect_text(id: StringName) -> String:
	match id:
		MANA_CAPACITY: return "+%d maximum mana per rank, up to %d ranks" % [MANA_PER_RANK, MANA_MAX_RANKS]
		AGILITY: return "+1 Agility per rank: defense, Reflex and initiative"
	return ""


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
		AGILITY:
			if rank <= 4:
				return 2
			return _original_ladder(2 * rank - 5) + _original_ladder(2 * rank - 4)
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
