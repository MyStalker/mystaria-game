class_name QuenchingBots
## Scripted players for the quenching minigame. Each is a small object; pass its `play` method
## to CraftBench.play() and keep the object in a variable while it plays:
##
##     var bot := QuenchingBots.Perfect.new()
##     var result := CraftBench.play(game, bot.play)
##
## They only call the minigame's public actions (choose_medium, lower, move_hand, lift_out) and
## read what is drawn on screen (tilt, hardness, stir bar), like a person would.


## Plays as well as possible: picks the Guide's medium at once, goes straight in, cancels the
## tongs' tilt exactly, stirs comfortably inside the required tempo and lifts out on the centre.
class Perfect:
	extends RefCounted
	var medium: StringName = &""
	var choose_at: float = 0.2
	var stroke_pixels: float = 18.0
	var _dir: float = 1.0
	var _last_stroke: float = 0.0

	func _init(p_medium: StringName = &"") -> void:
		medium = p_medium

	func play(g: QuenchingMinigame, dt: float) -> void:
		var t := g.elapsed()
		match g.phase:
			QuenchingMinigame.Phase.CHOOSE:
				if t >= choose_at:
					g.choose_medium(medium if medium != &"" else g.recommended_medium())
			QuenchingMinigame.Phase.READY:
				g.lower(g.hold_point())
				_last_stroke = t
			QuenchingMinigame.Phase.IN:
				var hand := g.hand
				hand.x = g.anchor.x - g.drift_degrees_at(t + dt) * g.cfg.pixels_per_degree
				if t - _last_stroke >= g.stroke_interval * 0.7:
					_dir = -_dir
					hand.y = g.anchor.y + _dir * stroke_pixels
					_last_stroke = t
				g.move_hand(hand)
				var c := g.cfg.target_centre
				var next := g.hardness + g.hardening_per_second() * dt
				if g.hardness >= g.cfg.target_min and absf(next - c) >= absf(g.hardness - c):
					g.lift_out()


## Plays like a person: takes a moment to choose and react, levels the tilt late and with an
## unsteady hand, stirs to a loose rhythm with the odd distraction, and lifts out a little early
## or late. Every error size is a setting in quenching.tres (the "Typical scripted player"
## group). Seeded, so a run repeats exactly.
class Typical:
	extends RefCounted
	var medium: StringName = &""
	## Separate streams for the hand, the stir rhythm and the lift-out, so a run repeats the
	## same way at any frame length or speed setting.
	var hand_rng := RandomNumberGenerator.new()
	var stroke_rng := RandomNumberGenerator.new()
	var release_rng := RandomNumberGenerator.new()
	var _cfg: QuenchingConfig
	var _ready_at: float = -1.0
	var _next_stroke: float = 0.0
	var _dir: float = 1.0
	var _jitter: float = 0.0
	var _next_jitter: float = 0.0
	var _release_error: float = 0.0

	func _init(seed_value: int = 1, p_medium: StringName = &"") -> void:
		hand_rng.seed = seed_value * 3 + 1
		stroke_rng.seed = seed_value * 3 + 2
		release_rng.seed = seed_value * 3 + 3
		medium = p_medium

	func play(g: QuenchingMinigame, dt: float) -> void:
		_cfg = g.cfg
		var t := g.elapsed()
		match g.phase:
			QuenchingMinigame.Phase.CHOOSE:
				if t >= _cfg.typical_choose_seconds:
					g.choose_medium(medium if medium != &"" else g.recommended_medium())
					_ready_at = _cfg.typical_choose_seconds + _cfg.typical_reaction_seconds
			QuenchingMinigame.Phase.READY:
				if t >= _ready_at:
					g.lower(g.hold_point())
					_next_stroke = _ready_at + _stroke_gap()
					_next_jitter = _ready_at
					_release_error = clampf(release_rng.randfn(0.0, _cfg.typical_release_error_seconds), -3.0 * _cfg.typical_release_error_seconds, 3.0 * _cfg.typical_release_error_seconds)
			QuenchingMinigame.Phase.IN:
				var hand := g.hand
				if t >= _next_jitter:
					_jitter = hand_rng.randfn(0.0, _cfg.typical_hand_jitter_pixels)
					_next_jitter += 0.15
				# Levels against the tilt as it looked a reaction time ago.
				hand.x = g.anchor.x - g.drift_degrees_at(maxf(0.0, t + dt - _cfg.typical_reaction_seconds)) * _cfg.pixels_per_degree + _jitter
				if t >= _next_stroke:
					_dir = -_dir
					hand.y = g.anchor.y + _dir * _cfg.typical_stroke_pixels
					_next_stroke += _stroke_gap()
				g.move_hand(hand)
				# Aims for the centre line; lets go a little early or late (the error is in
				# seconds at the medium's normal pace).
				var aim := g.cfg.target_centre + _release_error * g.cfg.hardness_per_second * g.cfg.hardening_rate(g.medium)
				if g.hardness >= aim and g.hardness > 1.0:
					g.lift_out()

	func _stroke_gap() -> float:
		var gap := maxf(0.12, stroke_rng.randfn(_cfg.typical_stroke_interval_seconds, _cfg.typical_stroke_jitter_seconds))
		if stroke_rng.randf() < _cfg.typical_lapse_chance:
			gap += _cfg.typical_lapse_seconds
		return gap


## Deliberately bad players, one per F route in the design.
## &"crack": water, never stirs, never levels, holds on until the head cracks.
## &"early": oil, lifts out at hardness 40 (too soft).
## &"late": oil, holds until hardness 96 (brittle).
## &"air": open air, gives up after 15 seconds (too soft).
## &"cold": dawdles until the head is below 800 degrees, then quenches in oil (too soft).
## &"idle": never does anything (timeout).
class Bad:
	extends RefCounted
	var mistake: StringName
	var _dir: float = 1.0
	var _last_stroke: float = 0.0

	func _init(p_mistake: StringName) -> void:
		mistake = p_mistake

	func play(g: QuenchingMinigame, dt: float) -> void:
		var t := g.elapsed()
		match g.phase:
			QuenchingMinigame.Phase.CHOOSE:
				match mistake:
					&"crack": g.choose_medium(&"water")
					&"air": g.choose_medium(&"air")
					&"early", &"late": g.choose_medium(&"oil")
					&"cold":
						if t >= 6.0:
							g.choose_medium(&"oil")
			QuenchingMinigame.Phase.READY:
				g.lower(g.hold_point())
			QuenchingMinigame.Phase.IN:
				if mistake != &"crack":
					# Stirs and levels well, so only the named mistake matters.
					var hand := g.hand
					hand.x = g.anchor.x - g.drift_degrees_at(t + dt) * g.cfg.pixels_per_degree
					if t - _last_stroke >= g.stroke_interval * 0.7:
						_dir = -_dir
						hand.y = g.anchor.y + _dir * 18.0
						_last_stroke = t
					g.move_hand(hand)
				match mistake:
					&"early":
						if g.hardness >= 40.0:
							g.lift_out()
					&"late":
						if g.hardness >= 96.0:
							g.lift_out()
					&"air", &"cold":
						if g.elapsed() >= 15.0:
							g.lift_out()
