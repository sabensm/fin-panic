class_name Thumb
extends RefCounted
## Turns one thumb into swimming, hold to swim. No gestures to recognise: where the thumb is, right
## now, is the input. Pure, so tools/tests/controls_test.gd can check it. Positions are in 720-wide units (about
## 0.56 pt each on a 402 pt phone).
##   Down = swim. It points the way from where it landed, any way round (Mike: "full range of motion"); further = harder.
##   Lifted = glide, then float.
## The stick appears wherever the thumb lands and one control covers cruising and sprinting, as Apple's Human Interface
## Guidelines advise for touch movement (developer.apple.com/design/human-interface-guidelines/game-controls, read
## 2026-12-21).

const PIVOT := 75.0  ## near where it landed the thumb points from this far below, so small moves make small turns...
const PIVOT_FADE := [40.0, 130.0]  ## ...fading out over this much travel, until it points exactly where the thumb went
const EASY := 80.0  ## travel before it counts as pushing harder
const FULL := 175.0  ## travel for flat out
const REACH := 200.0  ## the stick's origin trails a thumb that goes further, so coming back answers at once

var down := false
var origin := Vector2.ZERO
var at := Vector2.ZERO
var sens := 1.0


func press(p: Vector2) -> void:
	down = true
	origin = p
	at = p


func move(p: Vector2) -> void:
	at = p
	var d := at - origin
	if d.length() > REACH / sens:
		origin = at - d.normalized() * REACH / sens


func lift() -> void:
	down = false


## Rad off straight ahead (right is +, ±PI is straight back).
func aim() -> float:
	var d := (at - origin) * sens
	return atan2(d.x, PIVOT * (1.0 - smoothstep(PIVOT_FADE[0], PIVOT_FADE[1], d.length())) - d.y)


## 0 easy .. 1 flat out.
func effort() -> float:
	if not down:
		return 0.0
	var d := (at - origin) * sens
	return clampf((d.length() - EASY) / (FULL - EASY), 0.0, 1.0)
