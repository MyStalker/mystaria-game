extends Node
## Entry point. For milestone 1 it opens the sandbox movement room. The integration pass will
## replace this with the test hub (underground / surface expeditions, restoration, debug).

const WORLD_SCENE := preload("res://world/world.tscn")


func _ready() -> void:
	var world: World = WORLD_SCENE.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
