class_name Blockouts
extends RefCounted
## Rough versions of the beaches still to be picked, for the ladder sheet. Never in the game: tools/ isn't exported.
## Models: art/source/scripts/build_blockouts.py.   tools/shots/title.sh crater

const DIR := "res://tools/shots/blockouts/"
const SEAT := [Vector3(0, 1.60, 4.45), PI + 0.22, 0.62]
const DAY := Vector3(0.60, 0.88, 0.98)
const PUFFS := [Vector3(-13, 14, 11), Vector3(15, 24, 12), Vector3(-10, 32, 10), Vector3(31, 11, 12), Vector3(-34, 16, 15)]

const LIST := {
	&"crater": {"name": "Longboard Bay", "gag": &"none", "dir": DIR, "sun": Vector2(48, 45),
		"key": Vector3(0.68, 0.56, 0.36), "fill": Vector3(0.36, 0.46, 0.68), "bounce": Vector3(0.42, 0.42, 0.46), "air": DAY, "haze": 330.0, "mood": Vector3.ONE,
		"sky": [Color("dff7f6"), Color("36a9ee"), Color("bfe6f8"), Color("93d8f6")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"tortoise": {"name": "Slowcoach Bay", "gag": &"none", "dir": DIR, "sun": Vector2(40, 55),
		"key": Vector3(0.68, 0.58, 0.36), "fill": Vector3(0.34, 0.47, 0.64), "bounce": Vector3(0.36, 0.46, 0.44), "air": Vector3(0.62, 0.95, 0.93), "haze": 300.0, "mood": Vector3(0.94, 1.05, 1.0),
		"sky": [Color("d3f8ee"), Color("2fb2e4"), Color("c4ecf0"), Color("8fe0ec")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"towers": {"name": "Monkey Tower Bay", "gag": &"none", "dir": DIR, "sun": Vector2(56, 24),
		"key": Vector3(0.70, 0.54, 0.30), "fill": Vector3(0.34, 0.47, 0.58), "bounce": Vector3(0.46, 0.44, 0.36), "air": Vector3(0.95, 0.90, 0.66), "haze": 230.0, "mood": Vector3(0.96, 1.03, 0.94),
		"sky": [Color("fff0b8"), Color("5fc3d8"), Color("ffdcb8"), Color("d4efd2")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"loaf": {"name": "Windy Loaf Bay", "gag": &"none", "dir": DIR, "sun": Vector2(58, 16),
		"key": Vector3(0.72, 0.47, 0.27), "fill": Vector3(0.36, 0.40, 0.64), "bounce": Vector3(0.52, 0.36, 0.42), "air": Vector3(1.0, 0.72, 0.62), "haze": 420.0, "mood": Vector3(1.05, 0.95, 0.98), "lamps": 0.6,
		"sky": [Color("ffc98a"), Color("6f8fdc"), Color("ffb3a4"), Color("ffc9bd")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"steps": {"name": "Nine Cats Bay", "gag": &"none", "dir": DIR, "sun": Vector2(44, 38),
		"key": Vector3(0.70, 0.55, 0.34), "fill": Vector3(0.34, 0.46, 0.70), "bounce": Vector3(0.44, 0.42, 0.50), "air": Vector3(0.80, 0.88, 1.0), "haze": 420.0, "mood": Vector3(0.88, 0.94, 1.06),
		"sky": [Color("e8f2ff"), Color("2b84de"), Color("d3e3fb"), Color("8cc4f5")], "clouds": [], "seat": SEAT, "life": []},
	&"puffin": {"name": "Midnight Sun Bay", "gag": &"none", "dir": DIR, "sun": Vector2(62, 9),
		"key": Vector3(0.66, 0.42, 0.36), "fill": Vector3(0.40, 0.42, 0.68), "bounce": Vector3(0.44, 0.34, 0.50), "air": Vector3(0.80, 0.66, 0.90), "haze": 900.0, "mood": Vector3(0.90, 0.88, 1.05),
		"sky": [Color("ffc3a0"), Color("6a70c8"), Color("f7a8b8"), Color("f2b4cf")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"jade": {"name": "Hammock Lagoon", "gag": &"none", "dir": DIR, "sun": Vector2(50, 48),
		"key": Vector3(0.70, 0.57, 0.35), "fill": Vector3(0.34, 0.48, 0.66), "bounce": Vector3(0.32, 0.50, 0.50), "air": Vector3(0.60, 0.94, 0.97), "haze": 520.0, "mood": Vector3(0.90, 1.08, 1.04),
		"sky": [Color("c9f7f2"), Color("1f9fea"), Color("bfeaf6"), Color("7fdcf3")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"palace": {"name": "The Pearl Palace", "gag": &"none", "dir": DIR, "sun": Vector2(60, 14),
		"key": Vector3(0.74, 0.48, 0.30), "fill": Vector3(0.33, 0.36, 0.62), "bounce": Vector3(0.56, 0.36, 0.46), "air": Vector3(1.0, 0.70, 0.72), "haze": 420.0, "mood": Vector3(1.0, 0.92, 1.05), "lamps": 1.0,
		"sky": [Color("ffd08c"), Color("5a62c4"), Color("ff9fae"), Color("ffb0b8")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"grand": {"name": "Coral Grand", "gag": &"none", "dir": DIR, "sun": Vector2(46, 46),
		"key": Vector3(0.70, 0.57, 0.36), "fill": Vector3(0.35, 0.46, 0.68), "bounce": Vector3(0.42, 0.44, 0.48), "air": Vector3(0.66, 0.90, 1.0), "haze": 620.0, "mood": Vector3(0.94, 1.05, 1.03),
		"sky": [Color("d2f3fb"), Color("1f8fe6"), Color("c6e6fa"), Color("7cc8f5")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"riviera": {"name": "Red Roof Riviera", "gag": &"none", "dir": DIR, "sun": Vector2(50, 44),
		"key": Vector3(0.70, 0.57, 0.36), "fill": Vector3(0.35, 0.46, 0.68), "bounce": Vector3(0.42, 0.44, 0.48), "air": Vector3(0.66, 0.90, 1.0), "haze": 560.0, "mood": Vector3(0.94, 1.05, 1.03),
		"sky": [Color("d2f3fb"), Color("1f8fe6"), Color("c6e6fa"), Color("7cc8f5")], "clouds": PUFFS, "seat": SEAT, "life": []},
	&"cabana": {"name": "Cabana Cove", "gag": &"none", "dir": DIR, "sun": Vector2(44, 48),
		"key": Vector3(0.70, 0.57, 0.36), "fill": Vector3(0.35, 0.46, 0.68), "bounce": Vector3(0.42, 0.44, 0.48), "air": Vector3(0.66, 0.90, 1.0), "haze": 520.0, "mood": Vector3(0.94, 1.05, 1.03),
		"sky": [Color("d2f3fb"), Color("1f8fe6"), Color("c6e6fa"), Color("7cc8f5")], "clouds": PUFFS, "seat": SEAT, "life": []},
}
