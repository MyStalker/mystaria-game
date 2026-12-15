class_name CraftHammerView
extends RefCounted
## The shared drawn hammer for the striking minigames (crush and press, assembly), seen from the
## side like their scenes: the head stands with its face down on the strike point and the handle
## runs off to one side to the hand. Drawn into any CanvasItem from its _draw().
##
## Pose (pose_for(), from CraftHammerCharge): 0 rests the face on the strike point, 1 is fully
## drawn back. Hammer, fist and forearm turn together about the smith's shoulder (above the hand,
## towards the head), so holding the button visibly lifts the head up and back over the shoulder
## in proportion to the charge; on release the pose falls back to 0 through the swing and the
## blow lands when it reaches 0.
##
## Straight mode (opts "straight", off by default; the smelting and sintering coal hammer turns it
## on): the head does not arc over the shoulder but rises straight up over the strike point and
## comes straight back down onto it, so it never moves left or right (Stalker, Dec 15: the coal
## hammer must come down exactly where it is aimed). Pressing and assembly keep the arc.
##
## Placeholder art drawn in code (handle, head with a bright face, grip wrap, a fist). Morrie will
## paint the real hammer; keep its pivot at the grip and its face at the strike point so this
## geometry still holds.

## How far a full pull-back turns the hammer about the shoulder, in degrees. 150: the head ends
## up above and a little behind the shoulder, as in a real overhead swing.
const PULLBACK_DEGREES := 150.0
## Where the shoulder is from the strike point, in hammer lengths (x toward the hand, y up).
const SHOULDER := Vector2(1.1, 0.45)
## Straight mode: how high a full pull-back lifts the head above the strike point, in hammer lengths.
const STRAIGHT_LIFT := 1.0

const WOOD := Color(0.62, 0.45, 0.27)
const WOOD_DARK := Color(0.36, 0.25, 0.14)
const STEEL := Color(0.52, 0.54, 0.6)
const STEEL_DARK := Color(0.28, 0.29, 0.34)
const STEEL_FACE := Color(0.82, 0.84, 0.88)
const GRIP := Color(0.3, 0.2, 0.14)
const HAND := Color(0.78, 0.6, 0.48)
const HAND_DARK := Color(0.5, 0.36, 0.28)
const SLEEVE := Color(0.32, 0.3, 0.36)


## The pose to draw `hammer` in. `rest` is how far it hangs back while idle or just picked up, so
## its face does not sit on the target; the pull-back rises from there to 1 with the charge and
## the swing brings it from wherever it was let go down to 0, faster at the end (the blow lands
## at 0).
static func pose_for(hammer: CraftHammerCharge, rest: float = 0.1) -> float:
	if hammer.charging:
		return lerpf(rest, 1.0, hammer.charge)
	if hammer.swinging:
		return swing_start_pose(hammer, rest) * (1.0 - hammer.swing_t * hammer.swing_t)
	return rest


## Where the current swing started from (the pose at release), for the motion trail.
static func swing_start_pose(hammer: CraftHammerCharge, rest: float = 0.1) -> float:
	return lerpf(rest, 1.0, float(hammer.blow_in_flight().get("charge", 0.0)))


## The angle (radians, screen rotation: positive lifts the head) the hammer is turned about the
## hand at `pose`.
static func angle_at(pose: float) -> float:
	return deg_to_rad(PULLBACK_DEGREES) * clampf(pose, 0.0, 1.0)


## Where the shoulder (the pivot of the swing) is for a hammer of `length` whose face rests on
## `strike`. `facing` 1 puts the hand to the right of the head, -1 to the left. `tilt` (radians)
## turns the whole rest pose about the strike point (assembly: square to a leaning handle).
static func shoulder_point(strike: Vector2, length: float, facing: float = 1.0, tilt: float = 0.0) -> Vector2:
	return strike + Vector2(SHOULDER.x * length * facing, -SHOULDER.y * length).rotated(tilt)


## Where the hand is at `pose`.
static func hand_point(strike: Vector2, pose: float, length: float, facing: float = 1.0, tilt: float = 0.0) -> Vector2:
	var sh := shoulder_point(strike, length, facing, tilt)
	var rest := strike + _rest_hand(length, facing).rotated(tilt)
	return sh + (rest - sh).rotated(angle_at(pose) * facing)


## Where the middle of the striking face is at `pose` (on `strike` at pose 0).
static func face_point(strike: Vector2, pose: float, length: float, facing: float = 1.0, tilt: float = 0.0) -> Vector2:
	var sh := shoulder_point(strike, length, facing, tilt)
	return sh + (strike - sh).rotated(angle_at(pose) * facing)


## Straight mode: where the strike point is carried to at `pose` (the whole hammer is drawn in its
## rest pose there): straight up from `strike`, never sideways.
static func straight_strike(strike: Vector2, pose: float, length: float) -> Vector2:
	return strike + Vector2(0.0, -STRAIGHT_LIFT * length * clampf(pose, 0.0, 1.0))


## Where the middle of the striking face is at `pose`, with the same `opts` as draw() (facing,
## tilt, straight).
static func face_point_for(strike: Vector2, pose: float, length: float, opts: Dictionary = {}) -> Vector2:
	if opts.get("straight", false):
		return straight_strike(strike, pose, length)
	return face_point(strike, pose, length, opts.get("facing", 1.0), opts.get("tilt", 0.0))


## Draws the hammer. `opts`:
##   facing  1 (hand to the right, default) or -1
##   tilt    radians the rest pose is turned about the strike point
##   alpha   0 to 1 (default 1)
##   trail   the pose the swing started from: draws faint copies along the arc while swinging
##   straight  true: the head rises straight up over `strike` and comes straight down (no arc)
static func draw(ci: CanvasItem, strike: Vector2, pose: float, length: float, opts: Dictionary = {}) -> void:
	var facing: float = opts.get("facing", 1.0)
	var tilt: float = opts.get("tilt", 0.0)
	var alpha: float = opts.get("alpha", 1.0)
	var trail: float = opts.get("trail", -1.0)
	var straight: bool = opts.get("straight", false)
	if trail > pose + 0.05:
		# Motion trail: ghosts of the head between where the swing started and where it is now.
		for i in 3:
			var p := lerpf(pose, trail, (i + 1) / 4.0)
			if straight:
				_draw_one(ci, straight_strike(strike, p, length), 0.0, length, facing, tilt, alpha * (0.22 - i * 0.06), true)
			else:
				_draw_one(ci, strike, p, length, facing, tilt, alpha * (0.22 - i * 0.06), true)
	if straight:
		_draw_one(ci, straight_strike(strike, pose, length), 0.0, length, facing, tilt, alpha, false)
	else:
		_draw_one(ci, strike, pose, length, facing, tilt, alpha, false)


static func _rest_hand(length: float, facing: float) -> Vector2:
	# The hand sits level with the middle of the head, `length` out to the side.
	return Vector2(length * facing, -_head_h(length) * 0.5)


static func _head_h(length: float) -> float:
	return length * 0.42


static func _draw_one(ci: CanvasItem, strike: Vector2, pose: float, length: float, facing: float, tilt: float, alpha: float, ghost: bool) -> void:
	var hand := hand_point(strike, pose, length, facing, tilt)
	var turn := tilt + angle_at(pose) * facing
	if not ghost:
		# The forearm, from the fist up toward the shoulder (the body is off to the side).
		var sh := shoulder_point(strike, length, facing, tilt)
		var arm_w := maxf(5.0, length * 0.11)
		ci.draw_line(hand, hand.lerp(sh, 0.85), Color(SLEEVE, alpha * 0.9), arm_w)
		ci.draw_circle(hand.lerp(sh, 0.85), arm_w * 0.5, Color(SLEEVE, alpha * 0.9))
	# Local frame: origin at the hand, the head out along -x * facing, face down (+y) at rest.
	ci.draw_set_transform(hand, turn, Vector2(facing, 1.0))
	var head_h := _head_h(length)
	var head_w := length * 0.2
	var shaft := maxf(3.0, length * 0.055)
	var head_c := Vector2(-length, 0.0)
	if not ghost:
		# Handle: tapers a little toward the head, with a grip wrap at the hand.
		var pts := PackedVector2Array([Vector2(length * 0.1, -shaft * 0.62), Vector2(-length + head_w * 0.5, -shaft * 0.45),
			Vector2(-length + head_w * 0.5, shaft * 0.45), Vector2(length * 0.1, shaft * 0.62)])
		ci.draw_colored_polygon(pts, Color(WOOD, alpha))
		ci.draw_line(Vector2(length * 0.1, shaft * 0.62), Vector2(-length + head_w * 0.5, shaft * 0.45), Color(WOOD_DARK, alpha), 1.5)
		ci.draw_rect(Rect2(-length * 0.22, -shaft * 0.7, length * 0.34, shaft * 1.4), Color(GRIP, alpha))
		for k in 4:
			var x := -length * 0.2 + k * length * 0.08
			ci.draw_line(Vector2(x, -shaft * 0.7), Vector2(x + length * 0.04, shaft * 0.7), Color(GRIP.darkened(0.4), alpha), 1.0)
	# Head: a block across the handle, face (bright) down toward the strike, peen up.
	var head := Rect2(head_c.x - head_w * 0.5, -head_h * 0.5, head_w, head_h)
	ci.draw_rect(head, Color(STEEL, alpha))
	ci.draw_rect(Rect2(head.position.x, head.position.y, head_w * 0.28, head_h), Color(STEEL_DARK, alpha * 0.7))
	# Peen: narrower, rounded top.
	ci.draw_rect(Rect2(head_c.x - head_w * 0.38, -head_h * 0.5 - head_h * 0.08, head_w * 0.76, head_h * 0.08), Color(STEEL_DARK, alpha))
	# Face: a bright, slightly wider band at the striking end.
	ci.draw_rect(Rect2(head_c.x - head_w * 0.56, head_h * 0.5 - head_h * 0.1, head_w * 1.12, head_h * 0.1), Color(STEEL_FACE, alpha))
	if not ghost:
		ci.draw_rect(head, Color(STEEL_DARK, alpha), false, 1.5)
		# Wedge in the eye where the handle comes through.
		ci.draw_rect(Rect2(head_c.x - shaft * 0.3, -shaft * 0.45, shaft * 0.6, shaft * 0.9), Color(WOOD_DARK, alpha))
		# The fist round the grip.
		var fist := Vector2(-length * 0.02, 0.0)
		ci.draw_circle(fist, shaft * 1.45, Color(HAND_DARK, alpha))
		ci.draw_circle(fist, shaft * 1.25, Color(HAND, alpha))
		for k in 3:
			var y := -shaft * 0.7 + k * shaft * 0.7
			ci.draw_line(fist + Vector2(-shaft * 0.9, y), fist + Vector2(shaft * 0.5, y), Color(HAND_DARK, alpha), 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
