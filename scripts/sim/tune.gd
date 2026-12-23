class_name Tune
extends RefCounted
## Every tuning number in Fin Panic. Never saved. Distances in metres, times in seconds.
## Sim space: x = sideways (right is +), y = distance swum (forward is +). The view maps y to -Z.
## Numbers marked (brief) come from the design brief; the rest are first guesses to tune by feel.

# --- Swimmer ---------------------------------------------------------------------------------------------------
const SWIM_SPEED := 6.0  ## m/s at an easy stroke (brief had 4; Mike: "a bit too slow")
const SPRINT_MULT := 1.65  ## at full effort (the thumb pushed all the way)
const SWIM_ACCEL := 16.0  ## m/s² getting up to speed
const EASE_OFF := 9.0  ## m/s² dropping from a sprint to an easy stroke
const GLIDE_DRAG := 0.95  ## share of the speed lost per second with the thumb lifted
const TIRED_SPEED_MULT := 0.6  ## winded: a doggy paddle, 40% slower (brief)
const TURN_FOLLOW := 13.0  ## how quickly the body comes round to where the thumb points
const TURN_RATE := 8.0  ## rad/s at most
const MAX_AIM := 1.25  ## rad off straight ahead (72°) for the bots, which only go onward
const BACK_FROM := 30.0  ## m behind your furthest where the tide starts to hold you...
const BACK_MAX := 40.0  ## ...and where it stops you: there's nothing left back there
const STEER_LOOK := 1.8  ## m ahead the bots aim for: smaller turns harder
const LANE_HALF := 12.0  ## buoy lines at x = ±12 m
const SWIMMER_RADIUS := 0.5

const STAMINA_SECONDS := 40.0  ## a full bar lasts 40 s of easy swimming (brief said 30; the first bot runs were always tired by 200 m)
const SPRINT_DRAIN := 4.5  ## how many times faster it drains at full effort
const FLOAT_REFILL := 16.0  ## s to fill the bar just floating (the shark comes closer meanwhile)
const WINDED_UNTIL := 0.15  ## once empty, you stay winded until this much is back
const SPRINT_FROM := 0.5  ## effort that counts as swimming hard (rides a wave, tears a net)

# Perfect dodge: a strike aimed at you that misses by a whisker. Earns stamina and distance from the shark.
const PERFECT_MARGIN := 1.0  ## m: how close its mouth has to come without biting
const PERFECT_STAMINA := 0.15
const PERFECT_GAIN := 2.0  ## m of gap won, on top of DODGE_GAIN

const REST_REFILL := 2.0  ## s to refill a whole bar on an island (brief)
const STUN_TIME := 0.7  ## jellyfish / debris hit: slowed and wobbly
const STUN_MULT := 0.45

# --- Islands ---------------------------------------------------------------------------------------------------
const FIRST_ISLAND := 75.0  ## the beach is at y = 0; the first island comes soon
const GAP_START := 80.0  ## m between islands at the start (about 15 s of swimming, as the brief had)
const GAP_END := 200.0  ## m between islands by GAP_END_AT
const GAP_END_AT := 2000.0
const ISLAND_X := [-7.0, 0.0, 7.0]  ## left, ahead, right (brief: reaching one takes steering)
const ISLAND_JITTER := 1.5
const ISLAND_RADIUS := [2.6, 3.4]  ## min, max (small islands)

# --- Sharks ----------------------------------------------------------------------------------------------------
const BREATHER_START := 4.0  ## s of calm water after leaving an island, early (brief)
const FIRST_BREATHER := 0.6  ## off the beach the first shark comes at once (Mike: the first island was too easy)
const BREATHER_LATE := 2.0  ## late (brief)
const BREATHER_LATE_AT := 1500.0
const SHARK_SPEEDUP_PER_500 := 0.02  ## sharks get 2% faster per 500 m (brief)
const SHARK_SPAWN_BEHIND := 13.0  ## the fin rises this far behind you
const SHARK_RISE_TIME := 1.1  ## s the fin takes to rise before it hunts
const TRAIL_TURN := 1.3  ## rad/s: how fast it swings round to stay on your tail when you turn
const IN_PLACE := 3.0  ## m from its place on your tail before it may strike, so strikes come from where you expect
const BERTH := 2.4  ## m it keeps clear of you while it does (only its special move bites)
const SHARK_CRUISE := 1.3  ## x swim speed while closing to stalking distance
const STALK_DIST := 5.5  ## m behind you while it waits to strike
const STALK_TIRED_CLOSE := 1.1  ## m/s it closes in on a tired swimmer
const CREEP := 0.28  ## m/s it closes in anyway while you just swim (Mike: you should feel the pressure)
const SPRINT_GAIN := 0.7  ## m/s of gap won back while swimming flat out
const FLOAT_CLOSE := 2.0  ## m/s it closes in while you float
const COMMIT := 0.25  ## s before a lunge starts that its line locks: after that, turning gets you out of it
const SIDE_LEAD := 0.4  ## how much of your sideways speed a strike allows for (all of it would hit an honest swerve)
const DODGE_GAIN := 1.4  ## m of gap a dodged special move wins back (it sulks a moment)
const CLOSE_CALL := 2.3  ## a miss this close counts as a close call
const CHASE_BITE := 1.2  ## once the gap is down to this, it just bites
const ATTACK_GAP := [0.5, 1.1]  ## s between special moves (min, max), shrinking a little with distance
const BITE_RADIUS := 0.85  ## mouth to swimmer centre
const BOUNCE_BACK := 6.0  ## an inner tube knocks the shark back this far
# Islands are solid to a shark (Mike: sharks swimming through them was "the most noticeable breaking part of the game").
const SHORE_BERTH := 2.2  ## m its middle keeps from the shore as it swims round (its side fins reach 1.9 m)
const SHORE_SIDE := 1.6  ## m its middle can never come closer than
const SHORE_TIP := 0.4  ## m its nose and tail can never come closer than
const SHARK_NOSE := 2.0  ## m from its middle to the tip of its nose, as built
const SHARK_TAIL := 3.2
const BEACH_SHORE := [-8.8, 13.8]  ## the beach you start from: middle (m behind its own y) and radius of its sea edge
const SULK_TIME := 2.6  ## circles once, then swims off
const INK_TIME := 3.0  ## shark swims to where you were (brief)

## Shark types. unlock = distance where it first appears. The brief had 300 / 700 / 1,200 m; brought closer on
## 2026-12-21 (Mike's OK) because a typical run ended before most of them.
const SHARKS := {
	&"great_white": {"name": "Great White", "unlock": 0.0, "tip": "Swerve when its fin sinks!"},  # i18n
	&"hammerhead": {"name": "Hammerhead", "unlock": 250.0, "tip": "Slip behind the head when it pauses!"},  # i18n
	&"tiger": {"name": "Tiger Shark", "unlock": 500.0, "tip": "Stripes flash: it cuts you off. Turn away as it charges!"},  # i18n
	&"bull": {"name": "Bull Shark", "unlock": 800.0, "tip": "It rams junk at you. Watch the wobble!"},  # i18n
}

# Great White: fin sinks, the water bulges, then a straight lunge.
const GW_TELL := 0.65  ## s (brief: about 0.6 s)
const GW_LUNGE_SPEED := 21.0
const GW_LUNGE_DIST := 18.0  ## m at most: far enough that swimming hard straight ahead never outruns it
const GW_RECOVER := 0.7  ## s shaking its head after a miss

# Hammerhead: zigzag sweeps across your lane, the head pausing at each edge.
const HH_LEGS := 3
const HH_PAUSE := 0.45  ## s the head pauses at each edge (the tell)
const HH_SPEED := 13.0  ## m/s along each sweep leg
const HH_OVERSHOOT := 3.5  ## m past you on each leg
const HH_HEAD_RADIUS := 1.05  ## wide hammer head
const HH_SLIDE := 7.0  ## m/s it slides out to one side before the first sweep, so it cuts across you
const HH_RECOVER := 0.6

# Tiger: swings wide with flashing stripes, gets ahead, turns to face you, charges back.
const TG_WIDE_X := 6.5  ## m out to the side while passing you
const TG_AHEAD := 9.0  ## m ahead when it turns
const TG_PASS_SPEED := 14.5
const TG_FACE := 0.55  ## s facing you before it charges
const TG_CHARGE_SPEED := 12.0
const TG_CHARGE_TIME := 2.4
const TG_TURN := 1.6  ## rad/s it can steer while charging
const TG_COMMIT := 7.0  ## m away: from here its line is fixed
const TG_RECOVER := 0.6

# Bull: lines up behind floating junk (it wobbles), then rams it at you.
const BL_LINEUP := 0.9  ## s the junk wobbles before it flies (the tell)
const BL_JUNK_SPEED := 15.5
const BL_JUNK_RADIUS := 0.7
const BL_JUNK_RANGE := 26.0  ## m it flies (was 18: it stopped short of a swimmer moving away from it)
const BL_RECOVER := 0.7
const BL_CHARGE_SPEED := 15.0  ## no junk nearby: a short charge like a weak lunge
const BL_CHARGE_DIST := 14.0

# Megalodon: a rare event, a giant wave rolls up from behind.
const MEG_FROM := 1200.0  ## (brief had 2,000; brought closer with the sharks above)
const MEG_FIRST := 100.0  ## m after MEG_FROM by which the first wave has come, for certain
const MEG_EVERY := [450.0, 800.0]  ## m between chances
const MEG_CHANCE := 0.5
const MEG_TELL := 2.2  ## s: the sea dips, a shadow crosses the horizon
const MEG_WAVE_START := 18.0  ## m behind you when the wave starts
const MEG_WAVE_SPEED := 13.0
const MEG_RIDE_TIME := 3.0  ## sprint as it reaches you to ride it
const MEG_RIDE_MULT := 2.4
const MEG_SWAMP_STAMINA := 0.3
const MEG_PUSH_SHARK := 10.0

# --- Pickups and hazards ---------------------------------------------------------------------------------------
const PICKUP_RADIUS := 0.9
const PICKUPS_PER_GAP := [1, 2]
## kind -> distance it starts appearing, and its pick weight.
const PICKUPS := {
	&"coconut": {"from": 0.0, "weight": 4.0},  ## +25% stamina (brief)
	&"tube": {"from": 0.0, "weight": 2.0},  ## blocks one bite (brief)
	&"ink": {"from": 100.0, "weight": 2.0},  ## shark loses you for 3 s (brief)
	&"surfboard": {"from": 250.0, "weight": 1.5},  ## 5 s fast, no drain (brief)
}
const COCONUT := 0.25
const TRAIL_COCONUT := 0.07  ## the small coconuts strung in trails
# --- Shells (the currency, only ever earned by swimming) --------------------------------------------------------
# They mark the risky line: through a buoy gap (the one with the net, if there is one), round a whirlpool, along a
# boat's row, and in trails that lead away from the next island.
const PERFECT_SHELLS := 3
const SHELL_ROPE := 3  ## in a line through the gap
const SHELL_NET := 3  ## more of them in the net behind it
const SHELL_WHIRL := 5  ## in an arc round the pull
const SHELL_BOAT := 4  ## along its row
const SHELL_BOAT_CHANCE := 0.6
const SHELL_TRAIL := 6
const SHELL_TRAIL_STEP := 2.0  ## m between them
const SHELL_TRAIL_EVERY := 110.0  ## m of gap per trail (at least one)

const SURF_TIME := 5.0
const SURF_MULT := 1.9

const JELLY_RADIUS := 0.7
const JELLY_STING := 0.1  ## stamina lost
const SEAWEED_MULT := 0.5  ## speed while tangled (you or the shark)
const CURRENT_PUSH := 2.2  ## m/s, forward or backward (brief: ride it or fight it)
const CURRENT_LEN := [12.0, 20.0]
const CURRENT_HALF_W := 2.6
const SEAWEED_RADIUS := [2.0, 3.2]

## Hazards per gap by distance: [from, jellies, seaweed patches, currents, junk, patterns]
## Patterns are set pieces: a jellyfish wall with one gap, a coconut trail that bends toward trouble, a jelly slalom.
const HAZARDS := [
	[0.0, 3, 0, 0, 0, 2],
	[300.0, 3, 1, 0, 0, 2],
	[700.0, 3, 1, 1, 0, 3],
	[800.0, 3, 1, 1, 2, 3],
	[1200.0, 3, 2, 1, 2, 3],
	[2000.0, 4, 2, 2, 3, 3],
]

# --- Water set pieces (Mike, round 3: "boats going across, nets and buoys force you to take a certain path, currents
# and whirlpools") -----------------------------------------------------------------------------------------------
# Boats: a speedboat crosses the lane. It honks first (a lane lights up across the water), then roars across.
const BOAT_SEE := 15.0  ## m ahead of you when the horn sounds
const BOAT_TELL := 0.8  ## s of horn before it sets off
const BOAT_SPEED := 17.0  ## m/s across
const BOAT_START_X := 19.0  ## starts this far out to the side
const BOAT_LEN := 4.6  ## along its travel (sideways)
const BOAT_HALF_W := 1.0  ## half its beam (along the swim)
# A hit is the worst thing in the water short of a bite (Mike: "a lot more" than a jellyfish, but not the end of the run):
# out cold, half the bar gone, the shark right behind you. It waits until you can swim straight again before it winds up.
const BOAT_HIT_STAMINA := 0.45
const BOAT_LEAVES := 0.15  ## ...but it never empties the bar: winded with a shark that close would be the end
const BOAT_DAZE := 1.6  ## s you can't swim at all
const BOAT_GROGGY := 0.9  ## s slow and wobbly after that
const BOAT_GRACE := 0.5  ## s after coming round before the shark can bite
const BOAT_SHARK_GAP := 4.5  ## m: it comes to this (nearer, and a hammerhead gives no time to react) while you're out
const BOAT_AIR := 0.75  ## s of the daze spent flying (for the view)
const BOAT_KICK := 15.0  ## m/s it throws you along with it: about 8 m
const WAKE_HALF := 2.2  ## m either side of the boat's row
const WAKE_LIFE := 1.8  ## s a wake keeps pushing after the boat passes
const WAKE_PUSH := 7.0  ## m/s sideways, fading over its life (you and the shark)

# Buoy lines: a rope of buoys across the lane with gaps. The rope stops you; sharks dive under.
const ROPE_GAP := 3.4  ## m wide gap
const ROPE_STUCK_CLOSE := 2.2  ## m/s the shark closes while you're pressed against a rope or caught in a net
const CHANNEL_HALF := 2.6  ## half-width of a buoy channel
const CHANNEL_LEN := [14.0, 20.0]

# Nets: a floating fishing net. Swim in and you're caught until you sprint free or wriggle out; sharks get caught too.
const NET_SIZE := Vector2(5.0, 3.2)  ## width, depth
const NET_HOLD := 1.4  ## s before you wriggle out on your own
const NET_MULT := 0.2  ## speed while caught
const NET_SHARK_HOLD := 2.2  ## s a shark thrashes in a net

# Whirlpools pull you toward the middle and swirl you round; the middle spins you out. Sprint to pull free.
const WHIRL_RADIUS := [4.2, 5.4]
const WHIRL_PULL := 4.0  ## m/s toward the middle at the edge, more inside
const WHIRL_SWIRL := 5.0  ## m/s around
const WHIRL_CORE := 1.1  ## m: the spin-out
const WHIRL_STAMINA := 0.12
const WHIRL_SPIN := 1.1  ## s spinning (stunned)

# Rip currents: a band across the water that sweeps you sideways.
const RIP_PUSH := 5.0  ## m/s sideways
const RIP_LEN := [7.0, 11.0]  ## m deep

## Set pieces per gap by distance: [from, boats, buoy lines, whirlpools, rips]. Later stretches mix them.
## A buoy-line piece is one of: a line with one gap, two lines with gaps on opposite sides, a channel, a line whose
## second gap hides a net (nets come with buoy lines from 300 m).
const SET_PIECES := [
	[0.0, 1, 0, 0, 0],
	[110.0, 1, 1, 0, 0],
	[300.0, 1, 1, 1, 0],
	[550.0, 1, 1, 1, 1],
	[900.0, 2, 2, 1, 1],
	[1500.0, 2, 2, 2, 2],
]
const SET_PIECES_FROM := 25.0  ## m: nothing in the way just off the beach
const NETS_FROM := 300.0
const CHANNEL_FROM := 550.0


static func set_pieces_at(y: float) -> Array:
	var row: Array = SET_PIECES[0]
	for r: Array in SET_PIECES:
		if y >= float(r[0]):
			row = r
	return row


static func gap_at(y: float) -> float:
	return lerpf(GAP_START, GAP_END, clampf(y / GAP_END_AT, 0.0, 1.0))


static func breather_at(y: float) -> float:
	return lerpf(BREATHER_START, BREATHER_LATE, clampf(y / BREATHER_LATE_AT, 0.0, 1.0))


static func shark_mult(y: float) -> float:
	return 1.0 + SHARK_SPEEDUP_PER_500 * maxf(y, 0.0) / 500.0


static func hazards_at(y: float) -> Array:
	var row: Array = HAZARDS[0]
	for r: Array in HAZARDS:
		if y >= float(r[0]):
			row = r
	return row
