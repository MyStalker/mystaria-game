class_name SmeltingConfig
extends Resource
## Every number the smelting minigame plays by (BLACKSMITHING_DESIGN.md section 9.1). The values
## live in res://data/config/crafting/smelting.tres; features/crafting/minigames/smelting/TUNING.md
## explains each one in plain words.
##
## Not here, because they belong to someone else:
##   - the melting band and ideal temperature: the material (materials.tres: smelt_band_min,
##     smelt_band_max, smelt_ideal; Boughsteel 1250 / 1400 / 1325)
##   - heat loss and the hottest the furnace can get: the furnace tier (stations.tres:
##     furnace_heat_loss_per_second, furnace_max_temperature)
##   - par time: the recipe step (data/recipes/boughsteel_billets.tres, 30 s)
##   - stamina per pump, shovelful, sweep and hammer swing: stamina.tres (bellows_pump, add_fuel,
##     ash_scoop; sweeps and swings pay a share of ash_scoop)
##
## How grade enters (never as a cap on the score, only as harder play):
##   bellows power        heat per pump (40 at grade S / High, 28 at C / Low)
##   furnace + bellows precision (their average)  width of the ideal zone, and the draught sway
##   shovel power         coal one shovelful carries, and how big the blade is (a bigger blade for a
##                        bigger load). The shovel's sway is not used: Stalker (Dec 15) asked that
##                        no shovel move left and right by itself, so every grade grips and rocks
##                        the same and only the size differs.

@export_group("Heat")
## Furnace temperature when the step begins. The furnace is already lit and warm; the charge is
## cold. Lower means a longer heat-up before the melt bar starts to fill.
@export var start_temperature: float = 1000.0
## Degrees one pump adds with the best bellows (power 1.00), a clean fire bed and no ash.
## Scaled by the bellows' power, so grade C / Low bellows add 28.
@export var heat_per_pump: float = 40.0
## Seconds one bellows stroke takes. A press during a stroke is remembered and pumps again as
## soon as the stroke ends (one at most), so mashing Space does not add heat faster.
@export var pump_stroke_seconds: float = 0.35
## Seconds over which one pump's heat reaches the charge, with the best bellows (precision 1.00).
## This is "how evenly a pump heats" from the station table.
@export var heat_arrival_seconds_best: float = 0.35
## The same with the worst bellows (precision 0.70): the heat comes in later and more spread out,
## so it is easier to overshoot. The thermometer shows a hollow marker where the heat already on
## its way will take the furnace, so the player can allow for it.
@export var heat_arrival_seconds_worst: float = 2.2
## Degrees either side of the ideal temperature that count as "ideal", with the best furnace
## and bellows. Scaled by the average of their precision: 30 at High, 21 at Low.
@export var ideal_half_width: float = 30.0
## Largest draught swing in degrees, at the worst precision (Low furnace and bellows). The
## draught pushes the temperature up and down slowly; it is drawn as a needle on the chimney
## and an arrow by the thermometer, so the player can pump against it. 0 at High.
@export var draught_sway_max: float = 12.0
## Seconds for one full swing of the draught.
@export var draught_period_seconds: float = 7.0
## Lowest temperature shown on the thermometer.
@export var display_min_temperature: float = 800.0
## The thermometer shows this many degrees above the band (or up to the furnace's maximum, if
## lower), so the band is drawn the same size whatever the furnace.
@export var display_headroom_degrees: float = 200.0
## The furnace never cools below this (its walls stay warm).
@export var ambient_temperature: float = 300.0

@export_group("Fuel")
## Coal burning in the fire bed when the step begins (from the recipe's 3 coal; the rest of the
## coal goes into the steel as carbon), laid evenly across the bed in pieces. Too little to
## finish, so the player has to shovel more in during a normal run.
@export var start_fuel_lumps: float = 2.0
## Seconds one lump lasts at the ideal temperature. It burns faster when hotter, slower when
## colder (in proportion to the temperature). Bigger pieces burn faster (more surface).
@export var coal_burn_seconds: float = 12.0
## Burn rate never falls below this share of the normal rate, however cold the furnace is.
@export var min_burn_share: float = 0.25
## Below this much coal in the bed, the fire weakens and each pump adds proportionally less heat.
@export var full_fire_lumps: float = 1.0
## Below this much coal, the fuel gauge flashes and a sputter warns the player.
@export var fuel_low_warning_lumps: float = 0.6
## The fuel gauge reads full at this many lumps (display only: the bed holds as much as fits).
@export var fuel_gauge_lumps: float = 3.0
## Degrees a whole lump of fresh cold coal knocks off the furnace temperature (a shovelful of
## 1.5 lumps: 22).
@export var coal_chill: float = 15.0

@export_group("Shovel")
## Coal the best shovel (power 1.00) carries, in lumps. Scaled by the shovel's power: a grade C
## shovel (0.70) carries 1.05. Holding left click with the blade in the coal pile scoops pieces
## onto it until it holds this much.
@export var shovel_capacity_lumps: float = 1.5
## Pieces that come onto the shovel a second while the button is held with the blade in the pile.
## Each lands on the blade (or on the coal already there) and settles.
@export var scoop_pieces_per_second: float = 8.0
## Smallest and largest piece the shovel picks up, in lumps. A piece is not a whole lump of
## coal from the pack: the pack is drawn on a whole lump at a time as the shovel needs it.
@export var piece_fuel_min: float = 0.15
@export var piece_fuel_max: float = 0.55
## A tip-out over the bed is refused if the coal or ash under where it would pour is closer than
## this to the grate (the fire bed is full there).
@export var drop_min_clearance: float = 12.0
## Where the coal pile is, in firebox units (the bed runs from x 0 to firebox_width, y 0 is the
## grate, y down). The view draws the pile here, left of the furnace; its bottom is the floor.
@export var coal_pile_rect: Rect2 = Rect2(-88, 30, 64, 40)

@export_group("Shovel physics")
## Length of the blade's floor, heel wall to tip, with the best shovel (power 1.00), in firebox
## units (a piece of half a lump is about 15 across). A worse shovel is smaller all over (blade,
## heel, lip and the drawn painting): see shovel_size_exponent.
@export var shovel_blade_length: float = 40.0
## Height of the wall at the handle end of the blade (best shovel): coal heaped higher can roll off
## backwards.
@export var shovel_heel_height: float = 12.0
## The little lip at the tip (best shovel): how far back from the tip it starts rising and how high
## it rises. Coal has to climb it to slide off the front.
@export var shovel_lip_length: float = 8.0
@export var shovel_lip_height: float = 4.0
## How the blade's size follows the shovel's power (Stalker, Dec 15: "Shovels of higher quality
## should be larger, scooping more coal at once"). The blade is scaled by power ^ this, in length
## and height alike, so the drawn shovel and the physics blade stay one shape. 0.5 makes the blade's
## area grow with what it carries (shovel_capacity_lumps x power); higher makes worse shovels look
## smaller still. 0.75: a grade C shovel (power 0.70) is 0.77 the size of the best one.
@export_range(0.0, 2.0) var shovel_size_exponent: float = 0.75
## How quickly the blade follows the mouse (a critically damped spring, per second). Lower: more
## lag and a heavier feel. Critically damped, so it never swings past the mouse and back.
@export var shovel_follow_rate: float = 9.0
## Top speed (units a second) and top acceleration (units a second squared) of the blade. A mouse
## flicked faster than this is followed with a lag; the top acceleration is how hard a jerk can be.
@export var shovel_max_speed: float = 420.0
@export var shovel_max_accel: float = 1800.0
## Gravity for coal on and falling from the shovel (stronger than inside the bed so that the
## shovel's own motion is judged against it; about 200 units to a metre).
@export var shovel_gravity: float = 900.0
## Velocity a piece loses a second in the air.
@export var shovel_air_damping: float = 0.2
## Fastest a piece moves.
@export var shovel_piece_max_speed: float = 400.0
## Grip of coal on the blade, the same for every shovel: coal stays put while the blade's sideways
## push is less than this times how hard the coal presses on it. 0.8 holds a level load against
## about 0.8 g of sideways acceleration, and against tilting to 38 degrees when still. (Until Dec 15
## a worse shovel gripped less; grade now changes only the shovel's size.)
@export var shovel_grip: float = 0.9
## Coal on coal grips this share of what coal on the blade does.
@export_range(0.0, 2.0) var shovel_coal_on_coal_grip: float = 1.2
## Once sliding, a piece is slowed by this share of the grip (kinetic friction).
@export_range(0.0, 1.0) var shovel_slide_friction: float = 0.6
## How much the blade's acceleration pitches it, the same for every shovel: a steady push of 1 g
## tilts it by this many radians (a hard stop tips the tip down, a hard start lifts it). Always
## within the tilt limits. It only turns the blade about its middle, never moves it sideways.
@export var shovel_wobble: float = 0.22
## How quickly the tilt returns to what the player holds (per second), and how damped it is
## (1 = no overshoot; lower and it rocks a little).
@export var shovel_tilt_rate: float = 9.0
@export_range(0.1, 2.0) var shovel_tilt_damping: float = 0.6
## The blade never tips further than this either way by itself, whatever the motion or the wheel
## (degrees; tip down is towards pouring). Only a click tips it further, to empty it.
@export var shovel_tilt_down_limit_degrees: float = 24.0
@export var shovel_tilt_up_limit_degrees: float = 20.0
## Degrees one mouse wheel notch turns the held tilt (wheel down tips the blade down).
@export var shovel_tilt_step_degrees: float = 4.0
## A click tips the blade out to this angle (past vertical, so it empties), holds it there for
## shovel_dump_hold_seconds, then turns it back; it turns at shovel_tip_speed_degrees a second.
@export var shovel_dump_angle_degrees: float = 115.0
@export var shovel_tip_speed_degrees: float = 150.0
@export var shovel_dump_hold_seconds: float = 0.35
## Angle at which most of the coal pours off during a tip-out (where the bots aim and the view
## draws the pour line from).
@export var shovel_pour_angle_degrees: float = 35.0
## Over the bed the blade is held at least this far above the coal and ash (it goes into the fire
## bed's chamber, under the shelf the crucible stands on).
@export var shovel_bed_clearance: float = 8.0
## Coal flung this far above the heel wall is off the shovel (it falls).
@export var shovel_spill_height: float = 28.0

@export_group("Heat balance")
## Firebox units around a piece that its heat reaches (drawn as the glow under the crucible).
@export var coal_heat_spread: float = 18.0
## How lopsided the fire may be before the crucible heats unevenly. Balance is where the coal
## sits across the bed, weighted by fuel: 0 is even or all in the middle, -1 / +1 is all of it
## against the left / right wall.
@export_range(0.0, 1.0) var balance_limit: float = 0.3
## Below this much coal in the bed the fire is too small to heat the crucible unevenly.
@export var balance_min_fuel: float = 0.6
## Distance from the middle of the bed (firebox units) at which a piece counts fully to its
## side; closer in, it counts in proportion. Half the box width: a straight lever arm.
@export var balance_neutral_half_width: float = 50.0
## Seconds of lopsided fire (in total, less what has eased off) before the crucible cracks (an F).
@export var uneven_seconds_to_fail: float = 8.0
## How fast the uneven meter eases off while the fire is even, as a share of how fast it fills.
@export var uneven_recovery_rate: float = 1.0
## Each second of lopsided fire takes this many seconds' worth of precision credit away.
@export var uneven_penalty: float = 1.0

@export_group("Ash and powder")
## Ash made by each lump that burns away.
@export var ash_per_coal: float = 1.0
## Ash in one grain (the falling and settled particles). Powder grains choke the fire the same.
@export var ash_per_grain: float = 0.025
## Share of pump strength lost per unit of ash and powder in the box (18% each, so 3 = about half as strong, and the fire chokes out at 5.5). Brushing keeps it low; a bulk melt left unbrushed chokes..
@export var airflow_loss_per_ash: float = 0.18
## Ash already in the box when the step begins, spread across the floor.
@export var start_ash: float = 0.5

@export_group("Brush")
## Size of the bristle head, in firebox units.
@export var brush_width: float = 12.0
@export var brush_height: float = 5.0
## Seconds for one sweep while the right button is held (forward stroke, then the head lifts and
## comes back).
@export var brush_stroke_seconds: float = 0.35
## Share of the sweep spent on the forward stroke (the rest is the lift back).
@export_range(0.1, 1.0) var brush_forward_share: float = 0.7
## How far one stroke carries the head, in firebox units.
@export var brush_reach: float = 12.0
## Heaviest piece the brush can shove, in lumps. Bigger lumps stop the brush: break them with the hammer first.
@export var brush_push_max_fuel: float = 0.35
## How hard the bristles shove: the share of the way out of the head a piece is moved on each
## solver pass. Lower and the brush jams sooner against a row of coal.
@export_range(0.05, 1.0) var brush_shove: float = 0.15
## A light piece pressed this deep into the head (firebox units) jams the brush: there is more
## coal ahead than it can shove at once.
@export var brush_jam_overlap: float = 2.0
## Share of an `ash_scoop` stamina cost paid for each sweep of the brush.
@export var brush_stamina_share: float = 0.25

@export_group("Coal hammer")
## Hit points a piece of coal has per lump of fuel it holds (Stalker, Dec 15: coal has durability
## and needs the hammer to break). 2.5: a 0.55 lump has 1.4 and takes two full blows of the best
## hammer, a 0.3 piece has 0.75 and breaks with one good blow, and a weak tap only chips.
@export var coal_durability_per_lump: float = 2.5
## Pieces holding less coal than this (lumps) are too small to break further: the hammer does
## nothing to them (the brush shoves them anyway).
@export var coal_unbreakable_below: float = 0.22
## Hit points one full blow of the best hammer (power 1.00) takes off the piece under the head.
## Scaled by the hammer's power and by how far it was wound back (power = charge squared).
@export var hammer_hit_damage: float = 1.0
## Share of a blow the other pieces near the head take (they crack a little).
@export_range(0.0, 1.0) var hammer_splash_share: float = 0.25
## How close to where the hammer lands a piece's surface must be to be hit squarely, in firebox
## units.
@export var hammer_head_radius: float = 4.0
## Coal within this of the struck piece's surface (firebox units) takes the splash: touching or
## nearly touching pieces crack a little too.
@export var hammer_splash_radius: float = 3.0
## Seconds from empty to a full wind-up while left click is held (no overcharge: holding longer
## costs nothing).
@export var hammer_fill_seconds: float = 0.5
## Seconds the hammer takes to swing down after the button is let go; the blow lands at the end.
@export var hammer_swing_seconds: float = 0.15
## A blow carries charge ^ this of a full blow (2: half a wind-up carries a quarter).
@export var hammer_power_exponent: float = 2.0
## Length of the drawn hammer, hand to head, in firebox units (drawing only).
@export var hammer_length: float = 28.0
## Share of an `ash_scoop` stamina cost paid for each swing of the hammer.
@export var hammer_stamina_share: float = 0.5
## Share of a broken piece's fuel lost as coal powder.
@export_range(0.0, 1.0) var break_powder_share: float = 0.25
## Smallest piece a break leaves; a piece whose remains are too small to split turns wholly to
## powder.
@export var break_min_piece_fuel: float = 0.08
## Coal in one grain of powder, in lumps.
@export var powder_fuel_per_grain: float = 0.02
## Speed the broken pieces fly apart at.
@export var break_scatter_speed: float = 40.0

@export_group("Firebox physics")
## Size of the fire bed in firebox units (the view scales it to fit under the crucible).
@export var firebox_width: float = 100.0
@export var firebox_height: float = 60.0
## Coal piece radius for one whole lump; a piece's area follows its fuel.
@export var coal_radius_per_lump: float = 11.0
## Pieces smaller than this have burnt away.
@export var coal_min_fuel: float = 0.02
@export var box_gravity: float = 240.0
## Velocity lost per second in the air, and sideways while resting on something.
@export var coal_damping: float = 1.5
@export var coal_floor_friction: float = 14.0
@export var coal_max_speed: float = 120.0
## Fastest a piece moves sideways (after a knock or a shove from the brush).
@export var coal_max_side_speed: float = 20.0
## Resting pieces moving sideways slower than this (units a second) grip and mostly stay put, by
## coal_grip (0 = slide freely, 1 = stick). This lets coal heap up on one side.
@export var coal_grip_speed: float = 25.0
@export_range(0.0, 1.0) var coal_grip: float = 0.8
@export var solver_iterations: int = 4
## Columns the settled dust is kept in, and the height of one grain in firebox units.
@export var dust_columns: int = 32
@export var grain_height: float = 2.5
## Fastest a grain of dust falls.
@export var dust_fall_speed: float = 90.0
## Physics steps a second (fixed, whatever the frame rate or game speed).
@export var physics_steps_per_second: float = 60.0

@export_group("Melting")
## Seconds of melting at the ideal temperature per billet in the charge. The smelt step's
## `charge_billets` (2) multiplies it: 2 x 11 = 22 s of the 30 s par.
@export var melt_seconds_per_billet: float = 11.0
## Melting speed at the very edge of the band, as a share of the speed inside the ideal zone. It
## rises in a straight line to full speed at the edge of the ideal zone. Outside the band the
## melt bar does not move.
@export_range(0.0, 1.0) var melt_rate_at_band_edge: float = 0.2

@export_group("Scoring")
## Precision credit for a second: 1 inside the ideal zone, falling in a straight line to 0 this
## many degrees beyond its edge (and 0 anywhere outside the band). Measured from the moment the
## furnace first reaches the band until the melt completes.
@export var credit_falloff_degrees: float = 10.0
## Each second above the band takes this many seconds' worth of credit away.
@export var overheat_penalty: float = 2.0

@export_group("Failure")
## Total seconds above the band before the charge burns (an F). The burn meter does not drain.
@export var burn_seconds_to_fail: float = 4.0

@export_group("Scripted typical player (tests only)")
## How late the typical player reacts to what the thermometer shows, in seconds.
@export var bot_reaction_seconds: float = 0.3
## How far off the typical player's reading of the thermometer is, in degrees (each new reading
## is off by up to this much either way).
@export var bot_reading_error: float = 14.0
## How often the typical player takes a fresh look at the thermometer, in seconds.
@export var bot_reading_interval: float = 0.5
## How far from where they meant the typical player drops coal, in firebox units.
@export var bot_drop_error: float = 10.0
## How fast the scripted players carry the shovel (units a second) and how hard they start and
## stop it (units a second squared): calm, the way a person carries a full shovel.
@export var bot_carry_speed: float = 220.0
@export var bot_carry_accel: float = 420.0
## The typical player moves the shovel this much faster and harder than the perfect one.
@export var bot_typical_carry_haste: float = 1.25
## Height the scripted players carry the shovel at (firebox units; y 0 is the shelf under the
## crucible, the top of the fire bed's chamber): just above the coal pile, into the bed.
@export var bot_carry_y: float = 18.0
## The typical player goes for coal once the bed is down to full_fire_lumps plus this (they notice
## it bot_chore_delay later).
@export var bot_typical_coal_at: float = 0.6
## Ash (units) the typical player lets build up before brushing.
@export var bot_brush_at_ash: float = 1.2
## How fast the scripted players move the brush along, in firebox units a second.
@export var bot_brush_speed: float = 25.0
## Seconds the typical player takes to notice the fuel or ash needs seeing to.
@export var bot_chore_delay: float = 1.0
## How early the typical player lets go of the hammer, as a share of a full wind-up (each swing
## is let go at 1 minus up to this; the perfect player always winds it fully back).
@export_range(0.0, 1.0) var bot_hammer_early: float = 0.3
## Seconds the typical player stops pumping around each click on the coal pile or ash door (the
## hand is on the mouse, the eyes are off the thermometer).
@export var bot_chore_seconds: float = 0.8
