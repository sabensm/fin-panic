class_name Beaches
extends RefCounted
## The title screens: one beach = one line here plus its models (art/source/scripts/build_beaches.py). Looks only: every
## beach has the same outline, the same start and the same course. scripts/view/postcard.gd stages them.
## Debug: -- --beach=<id> shows one without owning it.
##
## near: the sand you start from (also drawn at the start of a swim)   vista: what's behind it, gone once you swim
## sun: towards the sun, from the title camera: degrees round from behind it (+ = right), degrees up
## key, fill, bounce, air: light colours (linear)   haze: m at which a third of a colour has gone   mood: tints the sea
## sky: low, high, cloud shade   clouds: (degrees right of the middle, degrees up, size)

const HOME: StringName = &"home"

const LIST := {
	&"home": {"name": "Lazy Crab Bay", "gag": &"crab", "sun": Vector2(62, 42),  # i18n
		"key": Vector3(0.68, 0.56, 0.36), "fill": Vector3(0.38, 0.47, 0.68), "bounce": Vector3(0.40, 0.40, 0.46),
		"air": Vector3(0.60, 0.88, 0.98), "haze": 120.0, "mood": Vector3.ONE,
		"sky": [Color("d6f5fb"), Color("4cb7f1"), Color("bde3f7")],
		"clouds": [Vector3(-13, 12, 12), Vector3(14, 20, 16), Vector3(-9, 30, 10), Vector3(30, 9, 12), Vector3(-34, 16, 15), Vector3(8, 38, 9)]},
}


static func current() -> StringName:
	var forced := StringName(Slip3.arg("--beach"))
	return forced if LIST.has(forced) else HOME
