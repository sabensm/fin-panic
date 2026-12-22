extends SwimBot
## The swimmer in the music demo clip: dodges well at first, lies on the island for a while, then slips up on the
## second leg so the clip has a catch in it.
const REST := 7.0
var _legs := 0
var _lie := 0.0
var _leg_t := 0.0

func _init(seed_value := 1) -> void:
	super(seed_value, true, 1.0)

func input(sim: RunSim, dt: float) -> Dictionary:
	if sim.mode == RunSim.Mode.REST:
		_lie += dt
		_leg_t = 0.0
		var out := super(sim, dt)
		out.leave = _lie > REST and sim.islands_reached > 0
		if out.leave and _legs == 0:
			_legs = 1
			sim.next_type = &"hammerhead"
		return out
	_leg_t += dt
	if _legs == 1 and _leg_t > 9.0:
		skill = 0.0
		dodge = false
	return super(sim, dt)
