class_name SharedHammerArt
extends RefCounted
## Morrie's painted shared hammer (assets/crafting/shared_tools/, 0205 delta, candidate) for the
## striking minigames that use CraftHammerView's arc: crush and press, and assembly. Drawing only:
## the pose, the strike point, the shoulder pivot and the angle all come from CraftHammerView, so
## where the blow lands and when are unchanged. The coal hammer's straight mode (smelting,
## sintering) is not painted here and keeps the code drawing.
##
## The art is one composite (head, handle, Rascal's fist and forearm) painted at rest, with the
## grip pivot at RUNTIME_PIVOT (manifest runtime_pivot). Morrie's raised pose is the same paint
## rotated about that grip, so the rest composite turned by the swing angle is used for every pose.
## Placement: the middle of the striking face (FACE, measured from the art's alpha) sits on the
## strike point at pose 0 and the face-to-grip distance along the handle is the hammer length;
## then hammer, fist and forearm turn together about CraftHammerView's shoulder.

const PATH := "res://assets/crafting/shared_tools/shared_hammer_rest.png"
## Grip pivot in the runtime canvas (manifest runtime_pivot).
const RUNTIME_PIVOT := Vector2(249.0, 185.0)
## Middle of the striking face (bottom of the head body) in the runtime canvas.
const FACE := Vector2(51.0, 245.0)
## The head (with its collar), for the faint swing trail.
const HEAD_REGION := Rect2(24.0, 124.0, 80.0, 126.0)

static var _tex: Texture2D
static var _tried := false


static func texture() -> Texture2D:
	if not _tried:
		_tried = true
		if ResourceLoader.exists(PATH):
			_tex = load(PATH) as Texture2D
	return _tex


static func available() -> bool:
	return texture() != null


## Draws the painted hammer like CraftHammerView.draw (same arguments and opts). Returns false,
## drawing nothing, when the art is missing or the opts ask for the straight coal hammer; the
## caller then draws CraftHammerView.
static func draw(ci: CanvasItem, strike: Vector2, pose: float, length: float, opts: Dictionary = {}) -> bool:
	var tex := texture()
	if tex == null or opts.get("straight", false):
		return false
	var facing: float = opts.get("facing", 1.0)
	var tilt: float = opts.get("tilt", 0.0)
	var alpha: float = opts.get("alpha", 1.0)
	var trail: float = opts.get("trail", -1.0)
	if trail > pose + 0.05:
		for i in 3:
			var p := lerpf(pose, trail, (i + 1) / 4.0)
			ci.draw_set_transform_matrix(transform_at(strike, p, length, facing, tilt))
			ci.draw_texture_rect_region(tex, HEAD_REGION, HEAD_REGION, Color(1, 1, 1, alpha * (0.22 - i * 0.06)))
	ci.draw_set_transform_matrix(transform_at(strike, pose, length, facing, tilt))
	ci.draw_texture(tex, Vector2.ZERO, Color(1, 1, 1, alpha))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true


## Art pixels to screen at `pose`: the rest placement (face on `strike`, scaled to `length`,
## mirrored for facing -1, turned by `tilt` about the strike point), then turned about the
## shoulder by CraftHammerView.angle_at(pose).
static func transform_at(strike: Vector2, pose: float, length: float, facing: float = 1.0, tilt: float = 0.0) -> Transform2D:
	var s := length / (RUNTIME_PIVOT.x - FACE.x)
	var a := CraftHammerView.angle_at(pose) * facing
	var sh := CraftHammerView.shoulder_point(strike, length, facing, tilt)
	var m := Transform2D(a + tilt, Vector2.ZERO) * Transform2D(Vector2(s * facing, 0.0), Vector2(0.0, s), Vector2.ZERO)
	m.origin = sh + (strike - sh).rotated(a) - m.basis_xform(FACE)
	return m


## Where the grip (the paw's hold on the handle) is drawn at `pose`, in screen px.
static func grip_point(strike: Vector2, pose: float, length: float, facing: float = 1.0, tilt: float = 0.0) -> Vector2:
	return transform_at(strike, pose, length, facing, tilt) * RUNTIME_PIVOT
