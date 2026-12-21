class_name Slip3Perf
extends Node
## Frame-time log for phones and desktop: every INTERVAL seconds one line in user://perf.txt (on iOS user:// is the
## app's Documents folder; tools/pull_device_file.sh copies it off the phone):
##   t=30 fps=59.8 worst_ms=21.4 draws=212 prims=84k objects=140 mem=182MB vram=96MB
## Started by the debug argument --perf (`godot --path . -- --perf`, or a launch argument in Xcode), or by
## Slip3Perf.attach(get_tree()) from a game's own soak mode. Debug builds only: release builds never start it.

const PATH := "user://perf.txt"
const INTERVAL := 30.0

var _file: FileAccess
var _t := 0.0
var _frames := 0
var _worst := 0.0
var _since := 0.0


## Starts the log once (no-op in release builds or when it already runs). Call from a game's _ready.
static func attach(tree: SceneTree) -> void:
	if not OS.is_debug_build() or tree.root.has_node("Slip3Perf"):
		return
	var p := Slip3Perf.new()
	p.name = "Slip3Perf"
	tree.root.add_child.call_deferred(p)


## Starts it if the command line asked for it (--perf).
static func attach_if_asked(tree: SceneTree) -> void:
	if Slip3.flag("--perf"):
		attach(tree)


## Writes one line of your own into the log (a run finished, a level loaded), stamped with seconds since start.
static func note(tree: SceneTree, text: String) -> void:
	var p := tree.root.get_node_or_null("Slip3Perf") as Slip3Perf
	if p != null:
		p._line("t=%d %s" % [int(p._t), text])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_file = FileAccess.open(PATH, FileAccess.WRITE)
	_line("start %s kit=%s %s %s" % [Time.get_datetime_string_from_system(), Slip3.version(), OS.get_model_name(),
		DisplayServer.screen_get_size()])


func _process(delta: float) -> void:
	_t += delta
	_since += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _since < INTERVAL:
		return
	_line("t=%d fps=%.1f worst_ms=%.1f draws=%d prims=%dk objects=%d mem=%dMB vram=%dMB" % [
		int(_t), _frames / _since, _worst * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
	_frames = 0
	_worst = 0.0
	_since = 0.0


func _line(text: String) -> void:
	print("PERF " + text)
	if _file != null:
		_file.store_line(text)
		_file.flush()
