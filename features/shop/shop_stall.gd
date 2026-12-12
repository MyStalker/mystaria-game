class_name ShopStall
extends Node2D
## Placeholder market stall: a striped awning over a counter with a coin sign, with Mel standing
## beside it (four-way sprite char_mel_<facing>, turning to look at Rascal when he comes close).
## Purely visual; it does not block movement. The shop feature opens the stall screen with E nearby.

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()

## Mel's feet, relative to the stall's origin, and how near Rascal must be before Mel looks at him.
const NPC_FEET := Vector2(-29, 9)
const LOOK_RANGE := 5.0 * Grid.TILE_SIZE
var npc_facing: int = FacingDir.DOWN


func _process(_delta: float) -> void:
	_update_npc_facing()


func _draw() -> void:
	CharacterSprites.draw_character(self, &"mel", npc_facing, NPC_FEET)
	draw_rect(Rect2(-15, -4, 30, 14), Color(0, 0, 0, 0.3))
	# Posts and counter.
	draw_rect(Rect2(-14, -22, 3, 26), Color("6b4a2b"))
	draw_rect(Rect2(11, -22, 3, 26), Color("6b4a2b"))
	draw_rect(Rect2(-15, -4, 30, 10), Color("8a6239"))
	draw_rect(Rect2(-15, -4, 30, 3), Color("a87b4f"))
	# Goods on the counter: an ore lump, a handle, a pick head.
	draw_circle(Vector2(-8, -6), 2.5, Color(0.55, 0.36, 0.3))
	draw_rect(Rect2(-3, -7, 7, 2), Color(0.7, 0.52, 0.3))
	draw_rect(Rect2(6, -8, 5, 3), Color(0.7, 0.7, 0.75))
	# Striped awning.
	for i in 6:
		var c := Color("c94b3f") if i % 2 == 0 else Color("efe6d2")
		draw_rect(Rect2(-17 + i * 34.0 / 6.0, -28, 34.0 / 6.0 + 0.5, 7), c)
	draw_rect(Rect2(-17, -28, 34, 7), Color("5a2a24"), false, 1.0)
	# Silver coin sign.
	draw_circle(Vector2(0, -32), 4.0, Color("c9ccd3"))
	draw_circle(Vector2(0, -32), 4.0, Color("6e7078"), false, 1.0)
	if highlighted:
		draw_rect(Rect2(-38, -38, 57, 50), Color(1, 0.95, 0.6, 0.95), false, 1.5)


## Looks toward Rascal while he is within LOOK_RANGE, otherwise faces down (toward the camera).
func _update_npc_facing() -> void:
	var feet := global_position + NPC_FEET
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	var want := FacingDir.DOWN
	if player != null and player.global_position.distance_to(feet) < LOOK_RANGE:
		want = FacingDir.from_vector(player.global_position - feet, npc_facing)
	if want != npc_facing:
		npc_facing = want
		queue_redraw()
