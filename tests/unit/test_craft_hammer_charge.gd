extends TestCase
## CraftHammerCharge: the shared hold-to-charge hammer swing.


func _meter() -> CraftHammerCharge:
	var m := CraftHammerCharge.new()
	m.fill_seconds = 0.6
	m.sweet_centre = 0.75
	m.sweet_half_width = 0.08
	m.shake_cells_max = 0.6
	m.shake_interval = 0.03
	return m


func _hold_for(m: CraftHammerCharge, seconds: float, rng: RandomNumberGenerator = null) -> void:
	for i in roundi(seconds * 60.0):
		m.tick(1.0 / 60.0, rng)


func test_charge_rises_while_held_and_caps_at_full() -> void:
	var m := _meter()
	m.tick(1.0)
	check_near(m.charge, 0.0, 0.0001, "nothing charges until the button is held")
	m.hold()
	_hold_for(m, 0.3)
	check_near(m.charge, 0.5, 0.01, "half the fill time gives half a charge")
	_hold_for(m, 2.0)
	check_near(m.charge, 1.0, 0.0001, "charge stops at full")


func test_release_in_the_sweet_spot_is_a_full_blow() -> void:
	var m := _meter()
	m.hold()
	_hold_for(m, m.seconds_to(0.75))
	var r := m.release()
	check(r.in_sweet, "released at the centre: in the sweet spot")
	check_near(r.power, 1.0, 0.0001, "a full blow")
	check_near(r.error, 0.0, 0.02, "error is the distance from the centre")
	check(not m.charging and m.charge == 0.0, "letting go resets the swing")
	check(m.release().is_empty(), "a second release does nothing")


func test_early_release_carries_part_of_the_power() -> void:
	var m := _meter()
	m.hold()
	_hold_for(m, m.seconds_to(m.sweet_low() * 0.5))
	var r := m.release()
	check(not r.in_sweet, "too early is outside the sweet spot")
	check_near(r.power, 0.5, 0.03, "half way to the spot carries half the power")


func test_overcharge_shakes_fast_and_randomly() -> void:
	var m := _meter()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m.hold()
	_hold_for(m, m.seconds_to(0.8), rng)
	check(m.shake_offset() == Vector2.ZERO, "no shake inside the sweet spot")
	_hold_for(m, 1.0, rng)
	check_near(m.overcharge(), 1.0, 0.0001, "held to full: fully overcharged")
	var seen := {}
	var biggest := 0.0
	for i in 30:
		m.tick(1.0 / 60.0, rng)
		seen[m.shake_offset()] = true
		biggest = maxf(biggest, m.shake_offset().length())
	check(seen.size() >= 10, "the shake jumps to a new point many times a second (%d in half a second)" % seen.size())
	check(biggest <= m.shake_cells_max + 0.0001 and biggest > m.shake_cells_max * 0.3, "within the shake size (%.2f)" % biggest)
	var r := m.release()
	check_near(r.power, 1.0, 0.0001, "overcharging costs aim, not power")
	check(m.shake_offset() == Vector2.ZERO, "the shake stops on release")


func test_cancel_drops_the_swing() -> void:
	var m := _meter()
	m.hold()
	_hold_for(m, 0.2)
	m.cancel()
	check(not m.charging and m.charge == 0.0, "cancel empties the charge")
	check(m.release().is_empty(), "and nothing is struck")


# --- No-overcharge mode and the swing (pressing and assembly, Dec 15) -----------------------------

func _striker() -> CraftHammerCharge:
	var m := _meter()
	m.no_overcharge = true
	m.power_exponent = 2.0
	m.swing_seconds = 0.12
	return m


func test_default_hammer_is_unchanged() -> void:
	var m := CraftHammerCharge.new()
	check(not m.no_overcharge, "overcharge stays on by default (forging and carving)")
	check_near(m.swing_seconds, 0.0, 0.0001, "and blows land on release by default")
	m.hold()
	_hold_for(m, 0.3)
	m.release()
	check(not m.swinging, "so there is no swing to wait for")


func test_no_overcharge_holds_at_full_without_shaking() -> void:
	var m := _striker()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	m.hold()
	_hold_for(m, m.fill_seconds * 3.0, rng)
	check_near(m.charge, 1.0, 0.0001, "the charge rises to full and stays")
	check_near(m.overcharge(), 0.0, 0.0001, "no overcharge")
	check(m.shake_offset() == Vector2.ZERO, "no shake")
	check(m.in_sweet(), "a full charge counts as a full blow")
	var r := m.release()
	check_near(r.power, 1.0, 0.0001, "full power")


func test_no_overcharge_weak_swings_do_much_less() -> void:
	var m := _striker()
	check_near(m.power_share(0.5), 0.25, 0.0001, "half a charge: a quarter of a blow")
	check_near(m.power_share(0.25), 0.0625, 0.0001, "a quarter: a sixteenth")
	check_near(m.charge_for_power(0.25), 0.5, 0.0001, "charge_for_power is the inverse")
	m.power_exponent = 3.0
	check_near(m.power_share(0.5), 0.125, 0.0001, "the curve is a setting")


func test_pullback_grows_with_the_charge_and_falls_through_the_swing() -> void:
	var m := _striker()
	check_near(m.pullback(), 0.0, 0.0001, "resting before it is held")
	m.hold()
	var last := 0.0
	for i in 5:
		_hold_for(m, m.fill_seconds * 0.2)
		check(m.pullback() > last, "pulls back further the longer it is held (%.2f)" % m.pullback())
		last = m.pullback()
	_hold_for(m, m.fill_seconds)
	var r := m.release()
	check(m.swinging, "letting go starts the swing")
	check_near(m.pullback(), 1.0, 0.0001, "from fully back")
	var landed := m.tick(m.swing_seconds * 0.5)
	check(landed.is_empty(), "half way down nothing has landed")
	check(m.pullback() < 1.0 and m.pullback() > 0.0, "and the hammer is on its way down (%.2f)" % m.pullback())
	check(m.busy(), "it is busy")
	m.hold()
	check(not m.charging, "it cannot be wound back mid-swing")
	landed = m.tick(m.swing_seconds * 0.5 + 0.001)
	check(not landed.is_empty(), "the blow lands at the end of the swing")
	check_near(landed.power, r.power, 0.0001, "and it is the blow that was let go")
	check(not m.swinging and m.pullback() == 0.0, "the hammer rests on the target")


func test_cancel_drops_a_swing_in_flight() -> void:
	var m := _striker()
	m.hold()
	_hold_for(m, 0.2)
	m.release()
	m.cancel()
	check(not m.swinging, "cancel stops the swing")
	check(m.tick(1.0).is_empty(), "and nothing lands")
