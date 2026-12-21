class_name BootClock
extends RefCounted
## Start-up timing (from Golf Gone Far 1.0.1 and Sorry, Mayor). `mark(label)` records ms since engine start and the
## step's own cost; `finish()` writes the list to user://boot.txt (Documents on iOS) and stdout. Cheap enough to
## leave in release builds: a dozen lines, once per launch. Debug builds also write every mark the moment it happens
## to user://boot_live.txt, so a launch that never finishes still shows where it stopped.
##   BootClock.mark("world built")              anywhere during start-up
##   tools/pull_device_file.sh <UDID> boot.txt   copy it off a phone; tools/startup/measure.sh times cold launches

const OUT := "user://boot.txt"
const LIVE := "user://boot_live.txt"

static var _marks: Array = []
static var _last := 0
static var _done := false


static func mark(label: String) -> void:
	if _done:
		return
	var now := Time.get_ticks_msec()
	_marks.append([now, now - _last, label])
	if OS.is_debug_build():
		var line := "%6d ms  (+%5d)  %s" % [now, now - _last, label]
		print("BOOT " + line)
		var f := FileAccess.open(LIVE, FileAccess.READ_WRITE if _marks.size() > 1 and FileAccess.file_exists(LIVE) else FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line(line)
			f.close()
	_last = now


## The last mark: writes user://boot.txt. Later marks are ignored.
static func finish(label := "first playable frame") -> void:
	if _done:
		return
	mark(label)
	_done = true
	var text := report()
	print(text)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f:
		f.store_string(text + "\n")


static func done() -> bool:
	return _done


## The file's text: a header (version, build kind, wall clock, device), then one line per mark.
static func report() -> String:
	var lines := PackedStringArray()
	lines.append("boot %s debug=%s unix=%.3f device=%s" % [
		ProjectSettings.get_setting("application/config/version", ""), OS.is_debug_build(),
		Time.get_unix_time_from_system(), OS.get_model_name()])
	for m: Array in _marks:
		lines.append("%6d ms  (+%5d)  %s" % [m[0], m[1], m[2]])
	return "\n".join(lines)


## Tests only: start over.
static func reset() -> void:
	_marks.clear()
	_last = 0
	_done = false
