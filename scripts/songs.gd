class_name Songs
extends RefCounted
## The songs, and which one plays next (pure: no nodes, no save). A new song = one line here plus its files in
## assets/audio/music/<id>/ (tools/music/export_game.sh). Titles are names: they stay in English.

const ALL: Array[Dictionary] = [
	{"id": &"band", "name": "The Band Plays On", "bpm": 108.0, "land": [24, 8, 0]},
	{"id": &"surf", "name": "Undertow A-Go-Go", "bpm": 172.0, "land": [0, 16, 8]},
	{"id": &"shark", "name": "Rubber Shark", "bpm": 112.0, "land": [0, 8, 16]},
]  ## land: the bars an island's music starts from, in turn
const BARS := 32
const SECTION := 8  ## bars: each new swim starts this much further into the tune, so short runs don't repeat it
const RANDOM := &"random"
const OFF := &"off"
const DIR := "res://assets/audio/music/%s/%s.ogg"
const LAYERS: Array[String] = ["isle", "swim", "chase"]  ## same tune, same length, played together
const STINGS: Array[String] = ["pickup", "land", "perfect", "caught"]


static func get_song(id: StringName) -> Dictionary:
	for s in ALL:
		if s.id == id:
			return s
	return {}


static func bar_s(song: Dictionary) -> float:
	return 240.0 / float(song.bpm)


## What the picker steps through.
static func choices() -> Array[StringName]:
	var out: Array[StringName] = [RANDOM]
	for s in ALL:
		out.append(s.id)
	out.append(OFF)
	return out


static func step(from: StringName, by: int) -> StringName:
	var c := choices()
	return c[posmod(maxi(c.find(from), 0) + by, c.size())]


## The song for a choice: that one, or for random any but the one before.
static func pick(choice: StringName, last: StringName, roll: int) -> StringName:
	if not get_song(choice).is_empty():
		return choice
	var pool: Array[StringName] = []
	for s in ALL:
		if s.id != last:
			pool.append(s.id)
	return pool[posmod(roll, pool.size())]
