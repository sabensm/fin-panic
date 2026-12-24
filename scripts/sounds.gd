class_name Sounds
extends RefCounted
## Every sound effect (Beachcomber: coconuts, planks, bottles, shells and water; Mike's pick, 2026-12-22) and what plays
## it. Data only: scripts/feel.gd plays them. Files: assets/audio/sfx/<name>_<take>.wav, made by tools/sfx/final.py and
## already at their level, so 0 dB is right for all of them.
## Rule to keep: creaking wood is only ever a shark winding up. tools/tests/sounds_test.gd checks the rest.

const PATH := "res://assets/audio/sfx/%s_%d.wav"
const SHELL_STEPS := 10

## name -> how many takes there are
const TAKES := {
	&"splash": 3, &"stroke": 8, &"sprint": 4, &"puff": 2, &"low": 1, &"tired": 1,
	&"arrive_great_white": 1, &"arrive_hammerhead": 1, &"arrive_tiger": 1, &"arrive_bull": 1,
	&"windup_great_white": 4, &"windup_hammerhead": 4, &"windup_tiger": 2, &"windup_bull": 2, &"circle": 1,
	&"strike": 4, &"miss": 4, &"junkup": 1, &"goodbye": 1, &"perfect": 2, &"close": 2, &"caught": 3, &"slurp": 2, &"burp": 2,
	&"nut": 3, &"coconut": 2, &"tube": 1, &"ink": 1, &"surfboard": 1, &"island": 1,
	&"sting": 2, &"bonk": 2, &"tubepop": 1, &"horn": 1, &"motor": 1, &"boathit": 1, &"haha": 2,
	&"rope": 2, &"net": 1, &"netfree": 1, &"whirl": 1,
	&"megtell": 1, &"megwave": 1, &"megnow": 1, &"ride": 1, &"swamped": 1,
	&"best": 1, &"goal": 1, &"bank": 1, &"buy": 1, &"wear": 1, &"tap": 3,
	&"wake": 1, &"snip": 1, &"bray": 1, &"flop": 1, &"meow": 1, &"slurpoff": 1, &"whee": 1, &"shake": 1, &"topple": 1, &"hop": 1, &"leap": 1, &"waves": 1,
	&"shell_0": 1, &"shell_1": 1, &"shell_2": 1, &"shell_3": 1, &"shell_4": 1,
	&"shell_5": 1, &"shell_6": 1, &"shell_7": 1, &"shell_8": 1, &"shell_9": 1,
}

## No tune in them, so each play may also shift a little in pitch. Everything else stays in the songs' key.
const LOOSE: Array[StringName] = [&"splash", &"stroke", &"sprint", &"puff", &"strike", &"miss", &"nut", &"bonk", &"rope", &"tap", &"wear", &"hop"]

## These hold their level while a shark winds up; the rest step back (never the music).
const FRONT: Array[StringName] = [&"strike", &"caught", &"burp", &"perfect", &"tubepop", &"sting", &"horn", &"bonk", &"boathit", &"megtell", &"megwave", &"megnow", &"tired"]

## A shark state -> its wind-up and how long that state lasts (Tune).
const WINDUPS := {
	&"gw_tell": [&"windup_great_white", Tune.GW_TELL],
	&"bl_tell": [&"windup_great_white", Tune.GW_TELL],
	&"hh_pause": [&"windup_hammerhead", Tune.HH_PAUSE],
	&"tg_face": [&"windup_tiger", Tune.TG_FACE],
	&"bl_lineup": [&"windup_bull", Tune.BL_LINEUP],
}
const STRIKES: Array[StringName] = [&"gw_lunge", &"hh_leg", &"tg_charge", &"bl_charge", &"bl_ram"]

## Game event -> [sound, haptic, strength]. A haptic is a tap (light, medium, heavy, soft, rigid), a notice (success,
## warning) or a rumble (buzz: strength = ms). No sound here = played from the shark's state, or by Feel itself.
const EVENTS := {
	&"wake": [&"wake", &"light", 0.8],
	&"gag_crab": [&"snip", &"rigid", 0.7],  # what makes them run (gags.gd)
	&"gag_penguin": [&"bray", &"rigid", 0.7],
	&"gag_iguana": [&"flop", &"rigid", 0.8],
	&"gag_cats": [&"meow", &"rigid", 0.8],
	&"gag_octopus": [&"slurpoff", &"soft", 0.8],
	&"gag_pig": [&"whee", &"rigid", 0.9],
	&"gag_dog": [&"shake", &"buzz", 90.0],
	&"gag_domino": [&"topple", &"rigid", 0.8],
	&"hop": [&"hop", &"soft", 0.6],
	&"leap": [&"leap", &"", 0.0],
	&"push_off": [&"splash", &"medium", 0.8],
	&"stroke": [&"", &"", 0.0],
	&"sprint": [&"sprint", &"light", 0.7],
	&"too_tired": [&"puff", &"soft", 0.5],
	&"tired": [&"tired", &"warning", 1.0],
	&"shark_appear": [&"", &"warning", 1.0],
	&"tell": [&"", &"", 0.0],
	&"lunge": [&"", &"", 0.0],
	&"ram": [&"", &"", 0.0],
	&"miss": [&"miss", &"", 0.0],
	&"junk_up": [&"junkup", &"", 0.0],
	&"shark_gives_up": [&"goodbye", &"", 0.0],
	&"next_shark": [&"", &"", 0.0],
	&"perfect": [&"perfect", &"heavy", 1.0],
	&"close_call": [&"close", &"medium", 0.7],
	&"caught": [&"bonk", &"heavy", 1.0],  # then the ending (finale.gd), cue by cue
	&"fin_toss": [&"leap", &"", 0.0],
	&"fin_rise": [&"splash", &"medium", 1.0],
	&"fin_chomp": [&"caught", &"heavy", 1.0],
	&"fin_slurp": [&"slurp", &"light", 0.8],
	&"fin_flop": [&"swamped", &"buzz", 90.0],
	&"fin_burp": [&"burp", &"soft", 1.0],
	&"fin_hat": [&"hop", &"light", 0.7],
	&"pickup": [&"", &"medium", 0.6],
	&"tube_pop": [&"tubepop", &"heavy", 1.0],
	&"island": [&"island", &"success", 1.0],
	&"new_best": [&"best", &"success", 1.0],
	&"sting": [&"sting", &"rigid", 1.0],
	&"bonk": [&"bonk", &"heavy", 1.0],
	&"boat_horn": [&"horn", &"light", 0.8],
	&"boat_go": [&"motor", &"", 0.0],
	&"boat_hit": [&"boathit", &"heavy", 1.0],
	&"boat_shark": [&"haha", &"medium", 0.7],
	&"shark_spun": [&"haha", &"medium", 0.5],
	&"shark_netted": [&"haha", &"medium", 0.5],
	&"rope_bump": [&"rope", &"light", 0.8],
	&"net_caught": [&"net", &"rigid", 0.8],
	&"net_free": [&"netfree", &"medium", 0.8],
	&"spin_out": [&"whirl", &"buzz", 60.0],
	&"meg_tell": [&"megtell", &"buzz", 70.0],
	&"meg_wave": [&"megwave", &"soft", 1.0],
	&"ride": [&"ride", &"success", 1.0],
	&"swamped": [&"swamped", &"heavy", 1.0],
}
