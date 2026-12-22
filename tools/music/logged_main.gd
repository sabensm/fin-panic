extends "res://scripts/main.gd"
## The real game, writing down what happens and when, so music can be laid over the take exactly as the game would
## play it (tools/music/conduct.py reads the log). Only the demo recorder uses this.
var log_events: Array = []
var tick := 0

func _on_event(e: Dictionary) -> void:
	super(e)
	log_events.append({"t": tick, "kind": String(e.kind), "item": String(e.get("item", ""))})

func note(kind: String) -> void:
	log_events.append({"t": tick, "kind": kind, "item": ""})

func _pay(done: Array[Dictionary]) -> void:
	super(done)
	for g in done:
		note("goal")
