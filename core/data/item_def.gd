class_name ItemDef
extends Resource
## Data definition for an item. One .tres per item in res://data/items/.

enum Category { MATERIAL, TOOL, PLACEABLE, CONSUMABLE }

@export var id: StringName
@export var display_name: String = ""
@export var category: Category = Category.MATERIAL
@export var max_stack: int = 99
## Weight per unit; 0 for weightless. Physical inventory weight is not designed yet.
@export var weight: float = 1.0
@export var placeholder_color: Color = Color.WHITE
@export var icon: Texture2D
@export_multiline var description: String = ""
## What using it does (hotbar item buttons): stat -> amount, for "health", "mana", "food",
## "water". Empty for items with no use of their own.
@export var use_effects: Dictionary = {}
