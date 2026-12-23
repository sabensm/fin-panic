class_name Beaches
extends RefCounted
## The title screens: one beach = one line here plus its models (art/source/scripts/build_beaches.py). Looks only: every
## beach has the same outline, the same start and the same course. scripts/view/postcard.gd stages them.
## Debug: -- --beach=<id> shows one without owning it.
##
## near: the sand you start from (also drawn at the start of a swim)   vista: what's behind it, gone once you swim
## sun: towards the sun, from the title camera: degrees round from behind it (+ = right), degrees up
## key, fill, bounce, air: light colours (linear)   haze: m at which a third of a colour has gone   mood: tints the sea
## seat: where their hips are, which way they face, how far they lean back; lie: how they lie there (SwimmerView)
## life: what moves in the vista (Postcard._live)
## sky: low, high, cloud shade   clouds: (degrees right of the middle, degrees up, size)

const HOME: StringName = &"home"

const LIST := {
	&"home": {"name": "Lazy Crab Bay", "gag": &"crab", "sun": Vector2(50, 42),  # i18n
		"key": Vector3(0.68, 0.56, 0.36), "fill": Vector3(0.38, 0.47, 0.68), "bounce": Vector3(0.40, 0.40, 0.46),
		"air": Vector3(0.60, 0.88, 0.98), "haze": 190.0, "mood": Vector3.ONE,
		"sky": [Color("d6f5fb"), Color("4cb7f1"), Color("bde3f7")],
		"clouds": [Vector3(-13, 12, 12), Vector3(14, 20, 16), Vector3(-9, 30, 10), Vector3(30, 9, 12), Vector3(-34, 16, 15), Vector3(8, 38, 9)],
		"seat": [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62],
		"life": [{"part": "sail", "kind": &"sail", "from": 14.0, "to": 3.0, "far": 96.0, "speed": 0.011, "at": 0.12, "size": 2.7},
			{"part": "sail2", "kind": &"sail", "from": -17.0, "to": -7.0, "far": 47.0, "speed": 0.013, "at": 0.3, "size": 1.0},
			{"part": "bird", "kind": &"glide", "deg": 8.0, "wide": 3.5, "far": 60.0, "up": 13.5, "speed": 0.5, "at": 0.0, "size": 1.3},
			{"part": "bird", "kind": &"glide", "deg": 10.0, "wide": 2.5, "far": 64.0, "up": 16.0, "speed": -0.42, "at": 2.0, "size": 1.1}]},
}


static func current() -> StringName:
	var forced := StringName(Slip3.arg("--beach"))
	return forced if LIST.has(forced) else HOME
