class_name CraftItemDef
extends ItemDef
## An item crafting knows more about: billets, tool heads, finished tools, scrap, bought parts.
## One .tres per item in res://data/items/ (the Defs autoload registers it like any other item).

## True if the item carries a crafting grade (C, B, A or S) and a Quality. Ore, coal, scrap and
## bought parts are not graded and never limit a step.
@export var graded: bool = false
## For tools: the design (&"pickaxe", &"hammer", &"chisel", &"tongs", &"shovel", &"anvil").
## Empty for everything else.
@export var tool_design: StringName = &""
## The material (see data/config/crafting/materials.tres). Empty when it does not matter.
@export var material: StringName = &""
## Metal in the item, counted in units of ore. Decides the scrap returned after an F or when a
## finished item is melted down.
@export var metal_units: int = 0
## The scrap item its metal comes back as.
@export var scrap_item: StringName = &""
## Price class for the shop (&"light_tool", &"heavy_tool", &"anvil"); empty if not a tool.
@export var value_class: StringName = &""
## True for the workshop forge: bought at the shop (never crafted), and installed in the workshop
## the moment it is bought instead of going into the pack. Its grade is the forge tier.
@export var installs_forge: bool = false
