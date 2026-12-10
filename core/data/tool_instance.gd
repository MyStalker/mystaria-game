class_name ToolInstance
extends RefCounted
## Runtime state of one owned tool. Stats come from `def`; durability lives here.

var def: ToolDef
var durability: int


func _init(p_def: ToolDef) -> void:
	def = p_def
	durability = p_def.max_durability


func is_usable() -> bool:
	return durability > 0


## Consumes durability for one successful strike. Exhausted tools stay owned, just unusable.
func wear(amount: int = 1) -> void:
	durability = maxi(0, durability - amount)


func repair_full() -> void:
	durability = def.max_durability
