extends Control
## The test workshop on its own, without the world: the crafting screen with its own inventory,
## mana and workshop, stocked with materials for two pickaxes. Run from the project folder:
##
##   godot --path . res://features/crafting/workshop/test_workshop.tscn
##
## or open this scene in the editor and press F6. In the game itself the same screen opens with
## E at the stations beside Rascal's home.

var session: CraftSession
var screen: CraftScreen


func _ready() -> void:
	session = CraftSession.standalone()
	for item in [[&"iron_ore", 12], [&"coal", 8], [&"wooden_handle", 2]]:
		session.store.add(item[0], item[1])
	screen = CraftScreen.new()
	screen.closable = false
	screen.session = session
	add_child(screen)
