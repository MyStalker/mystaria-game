extends RefCounted
## What a body can do. V11 has no jump, so these limits are sandbox assumptions to tune.

## Empty tiles a jump can clear.
var jump_gap := 1
## Levels a jump can climb. 0 means ledges always need stairs.
var jump_rise := 0
## Levels a body can safely step or jump down.
var drop_max := 1


static func player() -> RefCounted:
	return new()


static func no_jump() -> RefCounted:
	var r = new()
	r.jump_gap = 0
	return r


## Far beyond the player. Used only to find out WHICH leap makes a map impossible.
static func diagnostic() -> RefCounted:
	var r = new()
	r.jump_gap = 8
	r.jump_rise = 4
	r.drop_max = 12
	return r
