class_name Goals
extends RefCounted
## Three goals at a time, each paying shells. Finish one and a harder one of another kind takes its place after the run.
## Pure rules: main.gd feeds it the run and saves to_dict().
##
## "run" goals must be done within one run (`have` starts over each time); the others add up across runs. There is always
## at least one that adds up, so every run gets closer to something. A goal that gets nowhere for GIVE_UP runs is swapped, and
## comes back a step easier, so that goals keep paying (about 5 shells a run) however good somebody is.

const SLOTS := 3
const GIVE_UP := 5
const REST := 5  ## how many other kinds are offered before one comes back

## kind -> text, steps (how many, getting harder; the last one repeats), pay per step, from = best distance (m) needed
## before it's offered. `one` = the wording when the step is 1.
const POOL := {
	&"dist": {"run": true, "from": 0, "steps": [80, 200, 350, 500, 800, 1200, 2000], "pay": [15, 25, 35, 45, 60, 80, 120], "text": "Swim %d m in one run"},  # i18n
	&"shells": {"from": 0, "steps": [20, 60, 120, 250, 400], "pay": [15, 20, 30, 50, 70], "text": "Collect %d shells"},  # i18n
	&"perfects": {"from": 0, "steps": [2, 6, 12, 25, 50], "pay": [15, 25, 35, 50, 80], "text": "Make %d perfect dodges"},  # i18n
	&"islands": {"from": 0, "steps": [3, 8, 15, 30], "pay": [15, 25, 35, 55], "text": "Reach %d islands"},  # i18n
	&"islands_run": {"run": true, "from": 100, "steps": [2, 4, 6, 9], "pay": [15, 30, 45, 70], "text": "Reach %d islands in one run"},  # i18n
	&"perfects_run": {"run": true, "from": 60, "steps": [2, 4, 7, 12], "pay": [20, 35, 50, 80], "text": "%d perfect dodges in one run"},  # i18n
	&"shells_run": {"run": true, "from": 60, "steps": [12, 25, 45, 80], "pay": [15, 25, 40, 70], "text": "Collect %d shells in one run"},  # i18n
	&"nonstop": {"run": true, "from": 150, "steps": [150, 250, 400, 600], "pay": [20, 35, 55, 80], "text": "Swim %d m without an island"},  # i18n
	&"surf": {"from": 250, "steps": [2, 5, 10], "pay": [20, 30, 45], "text": "Ride %d surfboards"},  # i18n
	&"boat_shark": {"from": 100, "steps": [1, 3, 6], "pay": [25, 45, 70], "text": "Get %d sharks hit by a boat"},  # i18n
	&"net_shark": {"from": 350, "steps": [1, 3, 6], "pay": [25, 45, 70], "text": "Trap %d sharks in nets"},  # i18n
	&"spin_shark": {"from": 350, "steps": [1, 3, 6], "pay": [25, 45, 70], "text": "Spin %d sharks in whirlpools"},  # i18n
	&"dodge_hammerhead": {"from": 280, "steps": [2, 5, 12], "pay": [20, 35, 55], "text": "Perfect-dodge the Hammerhead %d times"},  # i18n
	&"dodge_tiger": {"from": 540, "steps": [2, 5, 12], "pay": [25, 45, 70], "text": "Perfect-dodge the Tiger Shark %d times"},  # i18n
	&"dodge_bull": {"from": 840, "steps": [2, 5, 12], "pay": [30, 50, 80], "text": "Perfect-dodge the Bull Shark %d times"},  # i18n
	&"ride": {"from": 1200, "steps": [1, 3, 6], "pay": [60, 90, 140], "text": "Ride %d Megalodon waves"},  # i18n
}
const ONE := {
	&"boat_shark": {"text": "Get a shark hit by a boat"},  # i18n
	&"net_shark": {"text": "Trap a shark in a net"},  # i18n
	&"spin_shark": {"text": "Spin a shark in a whirlpool"},  # i18n
	&"ride": {"text": "Ride a Megalodon wave"},  # i18n
}
const STARTERS: Array[StringName] = [&"dist", &"shells", &"perfects"]

var active: Array[Dictionary] = []  ## {id, need, pay, have, done, runs (since it was offered; one that adds up: since it last moved), was}
var steps := {}  ## kind -> how many of its steps are done
var recent: Array[StringName] = []  ## the last kinds to go
var _shells_seen := 0


func _init(saved := {}, best := 0.0) -> void:
	var s: Variant = saved.get("steps", {})
	if s is Dictionary:
		for k: Variant in s:
			if POOL.has(StringName(str(k))):
				steps[StringName(str(k))] = int(s[k])
	var gone: Variant = saved.get("recent", [])
	if gone is Array:
		for k: Variant in gone:
			if POOL.has(StringName(str(k))) and recent.size() < REST:
				recent.append(StringName(str(k)))
	var list: Variant = saved.get("active", [])
	if list is Array:
		for g: Variant in list:
			if g is Dictionary and POOL.has(StringName(str(g.get("id", "")))) and not bool(g.get("done", false)) \
					and not _has(StringName(str(g.id))) and active.size() < SLOTS:
				var made := _make(StringName(str(g.id)))
				made.have = clampi(int(g.get("have", 0)), 0, int(made.need) - 1)
				made.was = made.have
				made.runs = int(g.get("runs", 0))
				active.append(made)
	if active.is_empty() and steps.is_empty():
		for id in STARTERS:
			active.append(_make(id))
	_refill(best)


func to_dict() -> Dictionary:
	var list := []
	for g in active:
		list.append({"id": String(g.id), "have": g.have, "done": g.done, "runs": g.runs})
	var st := {}
	for k: StringName in steps:
		st[String(k)] = steps[k]
	return {"active": list, "steps": st, "recent": recent.map(func(k: StringName) -> String: return String(k))}


static func is_run(id: StringName) -> bool:
	return POOL[id].get("run", false)


static func text(g: Dictionary) -> String:
	if int(g.need) == 1 and ONE.has(g.id):
		return TranslationServer.translate(ONE[g.id].text)
	return String(TranslationServer.translate(POOL[g.id].text)) % int(g.need)


# --- A run -----------------------------------------------------------------------------------------------------

func start_run() -> void:
	_shells_seen = 0
	for g in active:
		if is_run(g.id) and not g.done:
			g.have = 0


## Something happened. Returns the goals it finished.
func on_event(e: Dictionary) -> Array[Dictionary]:
	match e.kind:
		&"perfect":
			return _add(&"perfects", 1) + _add(StringName("dodge_" + String(e.type)), 1)
		&"island":
			return _add(&"islands", 1 if e.get("new", false) else 0)
		&"pickup":
			return _add(&"surf", 1 if e.item == &"surfboard" else 0)
		&"boat_shark":
			return _add(&"boat_shark", 1)
		&"shark_netted":
			return _add(&"net_shark", 1)
		&"shark_spun":
			return _add(&"spin_shark", 1)
		&"ride":
			return _add(&"ride", 1)
	return []


## The run's own counts, every frame. Returns the goals they finished.
func on_run(sim: RunSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if sim.shells != _shells_seen:
		out += _add(&"shells", sim.shells - _shells_seen)
		_shells_seen = sim.shells
	out += _reach(&"dist", int(sim.dist))
	out += _reach(&"nonstop", int(sim.nonstop))
	out += _reach(&"islands_run", sim.islands_reached)
	out += _reach(&"perfects_run", sim.perfects)
	out += _reach(&"shells_run", sim.shells)
	return out


## The run is over: returns how the three stood (for the results), then swaps in new ones for the finished.
func end_run(best: float) -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for g in active:
		shown.append(g.duplicate())
		g.runs = 0 if not is_run(g.id) and int(g.have) > int(g.was) else int(g.runs) + 1
		g.was = g.have
		if not g.done and g.runs < GIVE_UP:
			keep.append(g)
			continue
		if not g.done:
			steps[g.id] = maxi(0, int(steps.get(g.id, 0)) - 1)
		recent.append(g.id)
	recent = recent.slice(-REST)
	active = keep
	_refill(best)
	return shown


# --- Picking ---------------------------------------------------------------------------------------------------

func _has(id: StringName) -> bool:
	return active.any(func(g: Dictionary) -> bool: return g.id == id)


func _make(id: StringName) -> Dictionary:
	var p: Dictionary = POOL[id]
	var i := clampi(int(steps.get(id, 0)), 0, (p.steps as Array).size() - 1)
	return {"id": id, "need": int(p.steps[i]), "pay": int(p.pay[i]), "have": 0, "was": 0, "done": false, "runs": 0}


## Fills the empty slots with any kind they've swum far enough for, never the last few to go.
func _refill(best: float) -> void:
	var skip := recent.duplicate()
	while active.size() < SLOTS:
		var adds_up := active.any(func(g: Dictionary) -> bool: return not is_run(g.id))
		var last := active.size() == SLOTS - 1
		var pool: Array[StringName] = []
		for id: StringName in POOL:
			if _has(id) or id in skip or best < float(POOL[id].from) or (last and not adds_up and is_run(id)):
				continue
			pool.append(id)
		if pool.is_empty():  # nothing else fits a new swimmer yet: take one back
			if skip.is_empty():
				return
			skip.pop_front()
			continue
		active.append(_make(pool.pick_random()))


func _add(id: StringName, n: int) -> Array[Dictionary]:
	for g in active:
		if g.id == id and n > 0:
			return _reach(id, int(g.have) + n)
	return []


func _reach(id: StringName, n: int) -> Array[Dictionary]:
	for g in active:
		if g.id == id and not g.done and n > int(g.have):
			g.have = mini(n, int(g.need))
			if n >= int(g.need):
				g.done = true
				steps[id] = int(steps.get(id, 0)) + 1
				return [g]
	return []
