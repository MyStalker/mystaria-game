class_name FacingDir
## Four-way facing shared by every character (Stalker, 2026-12-12: each character faces left,
## right, up and down). Directions are plain ints so they serialise and compare cheaply; use the
## constants below, never the raw numbers.

const DOWN := 0
const UP := 1
const LEFT := 2
const RIGHT := 3
const ALL: Array[int] = [DOWN, UP, LEFT, RIGHT]
## Asset-ID suffixes, indexed by direction (char_<character>_<suffix>).
const NAMES: Array[String] = ["down", "up", "left", "right"]

## How much the other axis must outweigh the current one before a diagonal turns the character.
## Stops flicker when moving or aiming close to 45 degrees.
const DEFAULT_STICKINESS := 1.2


## The facing for a direction vector. Picks the dominant axis; while the vector is close to a
## diagonal it keeps `current` if that is one of the two candidates, otherwise it prefers the side
## view. A zero vector keeps `current`.
static func from_vector(v: Vector2, current: int = DOWN, stickiness: float = DEFAULT_STICKINESS) -> int:
	if v.length_squared() < 0.000001:
		return current
	var horizontal := RIGHT if v.x > 0.0 else LEFT
	var vertical := DOWN if v.y > 0.0 else UP
	var ax := absf(v.x)
	var ay := absf(v.y)
	if is_horizontal(current):
		return vertical if ay > ax * stickiness else horizontal
	if current == vertical:
		return horizontal if ax > ay * stickiness else vertical
	# Facing the opposite vertical way: turn now, preferring the side view on a tie.
	return vertical if ay > ax else horizontal


static func to_vector(dir: int) -> Vector2:
	match dir:
		UP: return Vector2.UP
		LEFT: return Vector2.LEFT
		RIGHT: return Vector2.RIGHT
	return Vector2.DOWN


static func is_horizontal(dir: int) -> bool:
	return dir == LEFT or dir == RIGHT


static func name_of(dir: int) -> String:
	return NAMES[clampi(dir, 0, 3)]


static func opposite(dir: int) -> int:
	match dir:
		UP: return DOWN
		LEFT: return RIGHT
		RIGHT: return LEFT
	return UP
