extends RefCounted
## Store capture hooks for this game. Copy to tools/store/hooks.gd and fill in; grab.gd calls each one when it
## exists (any can await). `shot` is the NAME the capture was run with, so one file sets up every screenshot.
##   DEV=iphone69 NAME=title tools/store/run.sh
##   DEV=vid_iphone JOB=take NAME=play DUR=12 MOVIE=tools/store/out/takes/vid_iphone/play.avi tools/store/run.sh


## Right after the main scene is added: put the game in the state this shot shows.
func prepare(main: Node, shot: String) -> void:
	match shot:
		"title":
			pass  # the first screen as shipped
		"play":
			pass  # e.g. main.start_run(); or main.autoplay = true
		"store":
			pass  # e.g. main.open_store()
		_:
			pass


## Capture waits until this is true (at most 20 s): the first screen drawn, a level loaded.
func is_ready(main: Node) -> bool:
	return main.is_node_ready()


## Before each PNG of a JOB=shot run (index into TIMES): hide a tip, pause a timer.
func before_shot(_main: Node, _i: int) -> void:
	pass


## When a take starts recording: start the action the take films.
func take_start(_main: Node) -> void:
	pass


## A line per surveyed frame (and every 15 take frames): the score, the state. Helps pick moments by number.
func label(_main: Node) -> String:
	return ""
