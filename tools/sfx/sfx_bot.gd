extends SwimBot
## The swimmer in the sound-effects demo: chases shells, dodges well on the first two legs, slips up on the third.
## Leg 1 Great White, leg 2 Hammerhead, leg 3 Tiger, so three different warnings are heard in under a minute.
const REST := 3.4
const TYPES: Array[StringName] = [&"hammerhead", &"tiger", &"bull"]
var _isl := 0
var _lie := 0.0
var _slip := 0.0

func _init(seed_value := 1) -> void:
	super(seed_value, true, 1.0)
	greedy = true

func input(sim: RunSim, dt: float) -> Dictionary:
	if sim.mode == RunSim.Mode.REST:
		if _lie == 0.0 and sim.islands_reached > 0:
			sim.next_type = TYPES[mini(_isl, 2)]
			_isl += 1
		_lie += dt
		var out := super(sim, dt)
		out.leave = _lie > REST and sim.islands_reached > 0
		return out
	_lie = 0.0
	if _isl >= 2:
		_slip += dt
		if _slip > 6.0:
			skill = 0.0
			dodge = false
	return super(sim, dt)
