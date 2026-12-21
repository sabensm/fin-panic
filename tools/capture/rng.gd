extends RefCounted
## Named, separately seeded random streams for scripted scenes (game-agnostic).
## One stream per concern ("bag", "cosmetic", …) so a change in how many cosmetic random numbers
## an effect draws can't shift what the game deals. Each stream's seed is derived from the scene
## seed and the stream name, so it is the same on every run and every machine.

var base_seed := 0
var _streams := {}

func _init(p_seed: int) -> void:
	base_seed = p_seed

func stream(name: String) -> RandomNumberGenerator:
	if not _streams.has(name):
		var r := RandomNumberGenerator.new()
		r.seed = hash("%d/%s" % [base_seed, name])
		_streams[name] = r
	return _streams[name]

## Fisher–Yates with a stream (Array.shuffle uses the global RNG).
func shuffle(name: String, a: Array) -> void:
	var r := stream(name)
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
