class_name Beaches
extends RefCounted
## The title screens: one beach = one line here plus its models (art/source/scripts/build_beaches.py, build_resorts.py, build_starters.py). Looks only: every
## beach has the same outline, the same start and the same course. scripts/view/postcard.gd stages them.
## Debug: -- --beach=<id> shows one without owning it.
##
## vista: another beach's backdrop, borrowed (Tiki Bar and Snow Day, until they have their own)
## near: the sand you start from (also drawn at the start of a swim)   vista: what's behind it, gone once you swim
## sun: towards the sun, from the title camera: degrees round from behind it (+ = right), degrees up
## key, fill, bounce, air: light colours (linear)   haze: m at which a third of a colour has gone   mood: tints the sea
## seat: where their hips are, which way they face, how far they lean back; lie: how they lie there (SwimmerView)
## life: what moves in the vista (Postcard._live)
## sky: at the horizon, overhead, the clouds' undersides, a third of the way up   clouds: (degrees right of the middle, degrees up, size)

const HOME: StringName = &"home"

const LIST := {
	&"home": {"name": "Lazy Crab Bay", "gag": &"crab", "sun": Vector2(50, 42),
		"key": Vector3(0.68, 0.56, 0.36), "fill": Vector3(0.38, 0.47, 0.68), "bounce": Vector3(0.40, 0.40, 0.46),
		"air": Vector3(0.60, 0.88, 0.98), "haze": 190.0, "mood": Vector3.ONE,
		"sky": [Color("d6f5fb"), Color("4cb7f1"), Color("bde3f7"), Color("aadff6")],
		"clouds": [Vector3(-13, 12, 12), Vector3(14, 20, 16), Vector3(-9, 30, 10), Vector3(30, 9, 12), Vector3(-34, 16, 15), Vector3(8, 38, 9)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 14.0, "to": 3.0, "far": 96.0, "speed": 0.011, "at": 0.12, "size": 2.7},
			{"part": "sail2", "kind": &"sail", "from": -17.0, "to": -7.0, "far": 47.0, "speed": 0.013, "at": 0.3, "size": 1.0},
			{"part": "bird", "kind": &"glide", "deg": 8.0, "wide": 3.5, "far": 60.0, "up": 13.5, "speed": 0.5, "at": 0.0, "size": 1.3},
			{"part": "bird", "kind": &"glide", "deg": 10.0, "wide": 2.5, "far": 64.0, "up": 16.0, "speed": -0.42, "at": 2.0, "size": 1.1}]},
	&"cape": {"name": "Waddle Cove", "gag": &"penguin", "sun": Vector2(46, 32),
		"key": Vector3(0.65, 0.50, 0.32), "fill": Vector3(0.38, 0.45, 0.66), "bounce": Vector3(0.46, 0.40, 0.46),
		"air": Vector3(0.86, 0.80, 0.90), "haze": 420.0, "mood": Vector3(1.0, 0.98, 1.0),
		"sky": [Color("ffd8bd"), Color("56b2ee"), Color("f6d3d6"), Color("cfe9f4")],
		"clouds": [Vector3(17, 21, 11), Vector3(-15, 25, 9), Vector3(30, 14, 12), Vector3(-34, 18, 15), Vector3(9, 37, 9)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "cloth", "kind": &"flow"},
			{"part": "sail", "kind": &"sail", "from": -11.0, "to": 9.0, "far": 78.0, "speed": 0.009, "at": 0.1, "size": 1.9},
			{"part": "bird", "kind": &"glide", "deg": 12.0, "wide": 3.5, "far": 60.0, "up": 13.5, "speed": 0.5, "at": 0.0, "size": 1.3},
			{"part": "penguin", "kind": &"waddle", "at": Vector3(3.3, 2.16, 6.1), "yaw": 2.7, "size": 1.0},
			{"part": "penguin", "kind": &"waddle", "at": Vector3(2.75, 0.67, 4.1), "yaw": 3.3, "size": 0.9},
			{"part": "penguin", "kind": &"waddle", "at": Vector3(-3.2, 2.61, 6.4), "yaw": 3.5, "size": 1.05},
			{"part": "penguin", "kind": &"waddle", "at": Vector3(-4.5, 2.32, 6.7), "yaw": 3.0, "size": 0.85},
			{"part": "penguin", "kind": &"waddle", "at": Vector3(2.05, 0.66, 3.7), "yaw": 2.5, "size": 0.75}]},
	&"cabana": {"name": "Cabana Cove", "gag": &"iguana", "sun": Vector2(44, 48),
		"key": Vector3(0.70, 0.57, 0.36), "fill": Vector3(0.35, 0.46, 0.68), "bounce": Vector3(0.42, 0.44, 0.48),
		"air": Vector3(0.66, 0.90, 1.0), "haze": 480.0, "mood": Vector3(0.94, 1.05, 1.03),
		"sky": [Color("d2f3fb"), Color("1f8fe6"), Color("c6e6fa"), Color("7cc8f5")],
		"clouds": [Vector3(-3, 15, 9), Vector3(16, 25, 12), Vector3(-12, 34, 10), Vector3(31, 11, 12), Vector3(-34, 16, 15)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 19.0, "to": 9.0, "far": 40.0, "speed": 0.010, "at": 0.15, "size": 1.0},
			{"part": "sail2", "kind": &"sail", "from": -19.0, "to": -8.0, "far": 34.0, "speed": 0.012, "at": 0.1, "size": 0.8},
			{"part": "bird", "kind": &"glide", "deg": 9.0, "wide": 3.5, "far": 60.0, "up": 15.0, "speed": 0.5, "at": 0.0, "size": 1.3},
			{"part": "bird", "kind": &"glide", "deg": -5.0, "wide": 2.5, "far": 64.0, "up": 20.0, "speed": -0.42, "at": 2.0, "size": 1.1}]},
	&"cats": {"name": "Nine Cats Bay", "gag": &"cats", "sun": Vector2(44, 40),
		"key": Vector3(0.71, 0.57, 0.37), "fill": Vector3(0.36, 0.47, 0.70), "bounce": Vector3(0.44, 0.43, 0.52),
		"air": Vector3(0.80, 0.90, 1.0), "haze": 480.0, "mood": Vector3(0.86, 0.95, 1.06),
		"sky": [Color("e3f1ff"), Color("1f74d6"), Color("d3e3fb"), Color("7fbdf5")],
		"clouds": [Vector3(-15, 20, 8), Vector3(20, 33, 9), Vector3(-34, 14, 12)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "mill", "kind": &"mill", "at": Vector3(-19.84, 22.75, 88.0), "speed": 0.35},
			{"part": "sail", "kind": &"sail", "from": -13.0, "to": 5.0, "far": 74.0, "speed": 0.010, "at": 0.2, "size": 1.9},
			{"part": "bird", "kind": &"glide", "deg": -6.0, "wide": 3.0, "far": 60.0, "up": 15.0, "speed": 0.5, "at": 0.0, "size": 1.2},
			{"part": "cat_a", "run": "cat_a_run", "kind": &"cat", "at": Vector3(2.3, 2.02, 6.55), "yaw": 3.24, "end": Vector3(-2.75, 0.46, 1.9), "n": 0},
			{"part": "cat_b", "run": "cat_b_run", "kind": &"cat", "at": Vector3(3.05, 2.02, 6.6), "yaw": 2.99, "end": Vector3(-2.0, 0.46, 2.15), "n": 1},
			{"part": "cat_c", "run": "cat_c_run", "kind": &"cat", "at": Vector3(3.62, 2.02, 6.6), "yaw": 2.84, "end": Vector3(2.9, 0.46, 1.9), "n": 2},
			{"part": "cat_c", "run": "cat_c_run", "kind": &"cat", "at": Vector3(-2.6, 1.42, 6.55), "yaw": 3.34, "end": Vector3(2.2, 0.46, 2.2), "n": 3},
			{"part": "cat_a", "run": "cat_a_run", "kind": &"cat", "at": Vector3(-3.3, 1.42, 6.6), "yaw": 3.49, "end": Vector3(-3.4, 0.46, 2.2), "n": 4},
			{"part": "cat_b", "run": "cat_b_run", "kind": &"cat", "at": Vector3(1.95, 0.62, 4.6), "yaw": 2.89, "end": Vector3(1.5, 0.46, 1.95), "n": 5},
			{"part": "cat_a", "run": "cat_a_run", "kind": &"cat", "at": Vector3(2.45, 0.62, 3.75), "yaw": 2.69, "end": Vector3(0.85, 0.46, 1.75), "n": 6},
			{"part": "cat_c", "run": "cat_c_run", "kind": &"cat", "at": Vector3(-1.7, 0.62, 4.3), "yaw": 3.44, "end": Vector3(-1.35, 0.46, 1.85), "n": 7},
			{"part": "cat_b", "run": "cat_b_run", "kind": &"cat", "at": Vector3(-2.35, 0.62, 3.6), "yaw": 3.59, "end": Vector3(-0.7, 0.46, 1.7), "n": 8}]},
	&"lagoon": {"name": "Hammock Lagoon", "gag": &"octopus", "sun": Vector2(54, 17), "lamps": 0.9,
		"key": Vector3(0.70, 0.46, 0.33), "fill": Vector3(0.37, 0.40, 0.68), "bounce": Vector3(0.50, 0.38, 0.52),
		"air": Vector3(0.98, 0.70, 0.76), "haze": 420.0, "mood": Vector3(0.98, 0.98, 1.06),
		"sky": [Color("ffcf9c"), Color("5a78d8"), Color("ff9fb0"), Color("ffb9bf")],
		"clouds": [Vector3(-13, 17, 10), Vector3(15, 25, 11), Vector3(-9, 33, 9), Vector3(31, 11, 12), Vector3(-34, 16, 15)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": -5.0, "to": 4.0, "far": 84.0, "speed": 0.010, "at": 0.3, "size": 2.0},
			{"part": "bird", "kind": &"glide", "deg": -8.0, "wide": 3.0, "far": 60.0, "up": 17.0, "speed": 0.45, "at": 0.0, "size": 1.2},
			{"part": "bird", "kind": &"glide", "deg": 9.0, "wide": 3.0, "far": 60.0, "up": 14.0, "speed": -0.4, "at": 2.0, "size": 1.2}]},
	&"riviera": {"name": "Red Roof Riviera", "gag": &"pig", "sun": Vector2(48, 46),
		"key": Vector3(0.70, 0.57, 0.36), "fill": Vector3(0.36, 0.46, 0.68), "bounce": Vector3(0.44, 0.44, 0.48),
		"air": Vector3(0.66, 0.90, 1.0), "haze": 560.0, "mood": Vector3(0.94, 1.05, 1.03),
		"sky": [Color("d6f5f8"), Color("2196ea"), Color("c6e6fa"), Color("86d0f4")],
		"clouds": [Vector3(-13, 14, 11), Vector3(15, 24, 12), Vector3(-10, 32, 10), Vector3(31, 11, 12), Vector3(-34, 16, 15)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 17.0, "to": 4.0, "far": 46.0, "speed": 0.010, "at": 0.1, "size": 1.1},
			{"part": "sail2", "kind": &"sail", "from": -19.0, "to": -7.0, "far": 40.0, "speed": 0.012, "at": 0.1, "size": 0.9},
			{"part": "bird", "kind": &"glide", "deg": 4.0, "wide": 3.0, "far": 60.0, "up": 21.0, "speed": 0.5, "at": 0.0, "size": 1.2}]},
	&"harbour": {"name": "Golden Harbour", "gag": &"dog", "sun": Vector2(58, 18), "lamps": 1.0,
		"key": Vector3(0.74, 0.50, 0.27), "fill": Vector3(0.34, 0.40, 0.62), "bounce": Vector3(0.52, 0.40, 0.40),
		"air": Vector3(1.0, 0.80, 0.60), "haze": 460.0, "mood": Vector3(1.02, 0.97, 0.96),
		"sky": [Color("ffe2a4"), Color("3b8fdf"), Color("ffc9a0"), Color("bfe3f0")],
		"clouds": [Vector3(-14, 24, 10), Vector3(13, 30, 11), Vector3(-6, 37, 8), Vector3(34, 20, 12), Vector3(-34, 22, 13)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 5.0, "to": -3.0, "far": 46.0, "speed": 0.010, "at": 0.2, "size": 1.0},
			{"part": "bird", "kind": &"glide", "deg": -4.0, "wide": 3.0, "far": 60.0, "up": 19.0, "speed": 0.5, "at": 0.0, "size": 1.2},
			{"part": "bird", "kind": &"glide", "deg": 9.0, "wide": 3.0, "far": 60.0, "up": 23.0, "speed": -0.42, "at": 2.0, "size": 1.2}]},
	&"grand": {"name": "Coral Grand", "gag": &"domino", "sun": Vector2(46, 46),
		"key": Vector3(0.70, 0.57, 0.37), "fill": Vector3(0.36, 0.46, 0.68), "bounce": Vector3(0.46, 0.43, 0.49),
		"air": Vector3(0.72, 0.90, 1.0), "haze": 620.0, "mood": Vector3(0.94, 1.05, 1.03),
		"sky": [Color("ffeedd"), Color("2a92e8"), Color("ffd9d6"), Color("9fd8f6")],
		"clouds": [Vector3(-14, 16, 10), Vector3(15, 22, 11), Vector3(-10, 34, 9), Vector3(31, 11, 12), Vector3(-34, 16, 15)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 18.0, "to": 6.0, "far": 42.0, "speed": 0.010, "at": 0.15, "size": 1.0},
			{"part": "sail2", "kind": &"sail", "from": -19.0, "to": -8.0, "far": 38.0, "speed": 0.012, "at": 0.1, "size": 0.9},
			{"part": "bird", "kind": &"glide", "deg": 7.0, "wide": 3.0, "far": 60.0, "up": 22.0, "speed": 0.5, "at": 0.0, "size": 1.2},
			{"part": "flamingo", "kind": &"domino", "at": Vector3(-1.55, 0.62, 4.35), "yaw": 2.9, "n": 4},
			{"part": "flamingo", "kind": &"domino", "at": Vector3(-2.15, 0.62, 5.35), "yaw": 3.35, "n": 3},
			{"part": "flamingo", "kind": &"domino", "at": Vector3(-2.75, 0.62, 6.35), "yaw": 2.8, "n": 2},
			{"part": "flamingo", "kind": &"domino", "at": Vector3(-3.35, 0.62, 7.35), "yaw": 3.3, "n": 1},
			{"part": "flamingo", "kind": &"domino", "at": Vector3(-3.95, 0.62, 8.35), "yaw": 3.0, "n": 0}]},
	&"tiki": {"name": "Tiki Bar", "gag": &"crab", "vista": &"home", "sun": Vector2(50, 42),
		"key": Vector3(0.68, 0.56, 0.36), "fill": Vector3(0.38, 0.47, 0.68), "bounce": Vector3(0.40, 0.40, 0.46),
		"air": Vector3(0.60, 0.88, 0.98), "haze": 190.0, "mood": Vector3.ONE,
		"sky": [Color("d6f5fb"), Color("4cb7f1"), Color("bde3f7"), Color("aadff6")],
		"clouds": [Vector3(-13, 12, 12), Vector3(14, 20, 16), Vector3(-9, 30, 10), Vector3(30, 9, 12), Vector3(-34, 16, 15), Vector3(8, 38, 9)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 14.0, "to": 3.0, "far": 96.0, "speed": 0.011, "at": 0.12, "size": 2.7},
			{"part": "sail2", "kind": &"sail", "from": -17.0, "to": -7.0, "far": 47.0, "speed": 0.013, "at": 0.3, "size": 1.0},
			{"part": "bird", "kind": &"glide", "deg": 8.0, "wide": 3.5, "far": 60.0, "up": 13.5, "speed": 0.5, "at": 0.0, "size": 1.3}]},
	&"snow": {"name": "Snow Day", "gag": &"penguin", "vista": &"cape", "sun": Vector2(46, 32),
		"key": Vector3(0.56, 0.50, 0.42), "fill": Vector3(0.42, 0.50, 0.66), "bounce": Vector3(0.44, 0.46, 0.56),
		"air": Vector3(0.80, 0.90, 1.0), "haze": 160.0, "mood": Vector3(0.95, 0.99, 1.0),
		"sky": [Color("eaf4fb"), Color("6fbdec"), Color("d3e6f4"), Color("c4e4f6")],
		"clouds": [Vector3(17, 21, 11), Vector3(-15, 25, 9), Vector3(30, 14, 12), Vector3(-34, 18, 15), Vector3(9, 37, 9)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "cloth", "kind": &"flow"},
			{"part": "sail", "kind": &"sail", "from": -11.0, "to": 9.0, "far": 78.0, "speed": 0.009, "at": 0.1, "size": 1.9},
			{"part": "bird", "kind": &"glide", "deg": 12.0, "wide": 3.5, "far": 60.0, "up": 13.5, "speed": 0.5, "at": 0.0, "size": 1.3},
			{"part": "penguin", "kind": &"waddle", "at": Vector3(2.05, 0.66, 3.7), "yaw": 2.5, "size": 0.8}]},
}


const DIR := "res://art/export/beaches/"

static var extra := {}  ## rough beaches that don't ship (tools/shots/blockouts.gd)


static func line(id: StringName) -> Dictionary:
	return LIST[id] if LIST.has(id) else extra[id]


## The one an outfit has on (Cosmetics; nothing given: what the player has chosen).
static func current(outfit := {}) -> StringName:
	var forced := StringName(Slip3.arg("--beach"))
	return forced if LIST.has(forced) or extra.has(forced) else Cosmetics.ITEMS[(outfit if outfit.has(&"beach") else Cosmetics.outfit())[&"beach"]].place
