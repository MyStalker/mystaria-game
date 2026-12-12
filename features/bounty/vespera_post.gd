class_name VesperaPost
extends Node2D
## Dame Vespera at her guard post in the start area, beside a bounty board. She is drawn with her
## four-way sprite set (char_vespera_<facing>) and turns to look at Rascal when he comes close. The real town, dialogue and reactions come later; this is the
## delivery and contract hook (TACTICAL_COMBAT_DESIGN: deliver to Dame Vespera only).

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


## Her feet, relative to the post's origin, and how near Rascal must be before she looks at him.
const NPC_FEET := Vector2(-4, 11)
const LOOK_RANGE := 5.0 * Grid.TILE_SIZE
var npc_facing: int = FacingDir.DOWN


func _ready() -> void:
	z_index = 1


func _process(_delta: float) -> void:
	_update_npc_facing()


func _draw() -> void:
	# Bounty board.
	draw_rect(Rect2(10, -2, 3, 14), Color("5a3d22"))
	draw_rect(Rect2(4, -14, 16, 12), Color("a87b4f"))
	draw_rect(Rect2(4, -14, 16, 12), Color("5a3d22"), false, 1.0)
	for i in 3:
		draw_rect(Rect2(6 + i * 5, -12, 4, 5), Color("e8e0c8"))
	CharacterSprites.draw_character(self, &"vespera", npc_facing, NPC_FEET)
	if highlighted:
		draw_rect(Rect2(-16, -20, 38, 34), Color(1, 0.95, 0.6, 0.95), false, 1.5)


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
