class_name Tune
extends RefCounted
## Every tuning number in Fin Panic. Never saved. Distances in metres, times in seconds.
## Sim space: x = sideways (right is +), y = distance swum (forward is +). The view maps y to -Z.
## Numbers marked (brief) come from the design brief; the rest are first guesses to tune by feel.

# --- Swimmer ---------------------------------------------------------------------------------------------------
const SWIM_SPEED := 5.4  ## m/s forward, normal stroke (brief had 4; Mike: "a bit too slow")
const TIRED_SPEED_MULT := 0.6  ## at zero stamina: a tired doggy paddle, 40% slower (brief)
const SIDE_SPEED := 11.0  ## m/s max sideways, chasing the thumb
const SIDE_FOLLOW := 10.0  ## how quickly sideways speed closes on the thumb (higher = snappier)
const STEER_GAIN := 1.25  ## metres of swimmer per metre the thumb moves on the water
const LANE_HALF := 12.0  ## buoy lines at x = ±12 m
const SWIMMER_RADIUS := 0.5

const STAMINA_SECONDS := 40.0  ## a full bar lasts 40 s of normal swimming (brief said 30; the first bot runs were always tired by 200 m)
const DASH_COST := 0.15  ## a dash costs 15% of the bar (brief)
const DASH_TIME := 0.9  ## s (brief: about 1 s)
const DASH_MULT := 1.9  ## speed while dashing
const SPRINT_DRAIN := 3.0  ## hold-to-sprint mode: stamina drains this many times faster while held
const SPRINT_MULT := 1.7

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
const SHARK_CRUISE := 1.3  ## x swim speed while closing to stalking distance
const STALK_DIST := 5.5  ## m behind you while it waits to strike
const STALK_TIRED_CLOSE := 1.1  ## m/s it closes in on a tired swimmer
const CREEP := 0.28  ## m/s it closes in anyway while you just swim (Mike: you should feel the pressure)
const DASH_GAIN := 2.6  ## m of gap a dash wins back
const DODGE_GAIN := 1.4  ## m of gap a dodged special move wins back (it sulks a moment)
const CLOSE_CALL := 2.3  ## a miss this close counts as a close call
const CHASE_BITE := 1.2  ## once the gap is down to this, it just bites
const ATTACK_GAP := [0.5, 1.1]  ## s between special moves (min, max), shrinking a little with distance
const BITE_RADIUS := 0.85  ## mouth to swimmer centre
const BOUNCE_BACK := 6.0  ## an inner tube knocks the shark back this far
const SULK_TIME := 2.6  ## circles once, then swims off
const INK_TIME := 3.0  ## shark swims to where you were (brief)

## Shark types. unlock = distance where it first appears (brief).
const SHARKS := {
	&"great_white": {"name": "Great White", "unlock": 0.0, "tip": "Swerve when its fin sinks!"},
	&"hammerhead": {"name": "Hammerhead", "unlock": 300.0, "tip": "Slip behind the head when it pauses!"},
	&"tiger": {"name": "Tiger Shark", "unlock": 700.0, "tip": "Stripes flash: it cuts you off. Dash around it!"},
	&"bull": {"name": "Bull Shark", "unlock": 1200.0, "tip": "It rams junk at you. Watch the wobble!"},
}

# Great White: fin sinks, the water bulges, then a straight lunge.
const GW_TELL := 0.65  ## s (brief: about 0.6 s)
const GW_LUNGE_SPEED := 21.0
const GW_LUNGE_DIST := 9.0
const GW_RECOVER := 0.7  ## s shaking its head after a miss

# Hammerhead: zigzag sweeps across your lane, the head pausing at each edge.
const HH_LEGS := 3
const HH_PAUSE := 0.45  ## s the head pauses at each edge (the tell)
const HH_SPEED := 13.0  ## m/s along each sweep leg
const HH_OVERSHOOT := 3.5  ## m past you on each leg
const HH_HEAD_RADIUS := 1.05  ## wide hammer head
const HH_RECOVER := 0.6

# Tiger: swings wide with flashing stripes, gets ahead, turns to face you, charges back.
const TG_WIDE_X := 6.5  ## m out to the side while passing you
const TG_AHEAD := 9.0  ## m ahead when it turns
const TG_PASS_SPEED := 14.5
const TG_FACE := 0.55  ## s facing you before it charges
const TG_CHARGE_SPEED := 12.0
const TG_CHARGE_TIME := 1.5
const TG_TURN := 1.6  ## rad/s it can steer while charging
const TG_RECOVER := 0.6

# Bull: lines up behind floating junk (it wobbles), then rams it at you.
const BL_LINEUP := 0.9  ## s the junk wobbles before it flies (the tell)
const BL_JUNK_SPEED := 15.5
const BL_JUNK_RADIUS := 0.7
const BL_RECOVER := 0.7
const BL_CHARGE_SPEED := 15.0  ## no junk nearby: a short charge like a weak lunge
const BL_CHARGE_DIST := 6.0

# Megalodon: a rare event, a giant wave rolls up from behind.
const MEG_FROM := 2000.0  ## (brief)
const MEG_EVERY := [450.0, 800.0]  ## m between chances
const MEG_CHANCE := 0.5
const MEG_TELL := 2.2  ## s: the sea dips, a shadow crosses the horizon
const MEG_WAVE_START := 18.0  ## m behind you when the wave starts
const MEG_WAVE_SPEED := 13.0
const MEG_RIDE_TIME := 3.0  ## dash as it reaches you to ride it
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
const BOAT_HIT_STAMINA := 0.15
const BOAT_SHOVE := 4.0  ## m a hit throws you along with it
const WAKE_HALF := 2.2  ## m either side of the boat's row
const WAKE_LIFE := 1.8  ## s a wake keeps pushing after the boat passes
const WAKE_PUSH := 7.0  ## m/s sideways, fading over its life (you and the shark)

# Buoy lines: a rope of buoys across the lane with gaps. The rope stops you; sharks dive under.
const ROPE_GAP := 3.4  ## m wide gap
const ROPE_STUCK_CLOSE := 2.2  ## m/s the shark closes while you're pressed against a rope or caught in a net
const CHANNEL_HALF := 2.6  ## half-width of a buoy channel
const CHANNEL_LEN := [14.0, 20.0]

# Nets: a floating fishing net. Swim in and you're caught until you dash free or wriggle out; sharks get caught too.
const NET_SIZE := Vector2(5.0, 3.2)  ## width, depth
const NET_HOLD := 1.4  ## s before you wriggle out on your own
const NET_MULT := 0.2  ## speed while caught
const NET_SHARK_HOLD := 2.2  ## s a shark thrashes in a net

# Whirlpools pull you toward the middle and swirl you round; the middle spins you out. Dash to pull free.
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
