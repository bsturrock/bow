class_name FrameTimer
extends Node
## Where each frame's CPU time goes before rendering, timed from the engine's own frame signals:
##   physics  this frame's first physics_frame -> process_frame: physics scripts, navigation and the
##            Jolt step, for every tick the frame ran (0 on frames without a tick)
##   process  process_frame -> RenderingServer.frame_pre_draw: every _process, animation, tweens,
##            deferred calls
## The renderer's CPU and GPU sides come from RenderingServer's viewport measurements instead.
## Performance.TIME_PROCESS and TIME_PHYSICS_PROCESS can't be used for this: they hold the slowest
## frame of the last second and only change once a second.

var last := { "physics": 0.0, "process": 0.0 }    # ms, the last finished frame
var smooth := { "physics": 0.0, "process": 0.0 }  # ms, eased (the debug readout)
var frames := 0                 # frames finished
var ticks := 0                  # physics ticks seen

var _phys := -1                 # µs: this frame's first physics tick (-1: none yet)
var _proc := -1                 # µs: this frame's process start (-1: not started)
var _cur_physics := 0.0


func _enter_tree() -> void:
	get_tree().physics_frame.connect(_on_physics)
	get_tree().process_frame.connect(_on_process)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)


func _exit_tree() -> void:
	get_tree().physics_frame.disconnect(_on_physics)
	get_tree().process_frame.disconnect(_on_process)
	RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)


func _on_physics() -> void:
	physics_tick(Time.get_ticks_usec())


func _on_process() -> void:
	process_start(Time.get_ticks_usec())


func _on_pre_draw() -> void:
	pre_draw(Time.get_ticks_usec())


## A physics tick starts (`now` in µs; there can be none, one or several per frame).
func physics_tick(now: int) -> void:
	ticks += 1
	if _phys < 0:
		_phys = now


## The frame's process step starts: physics, if any ran, is over.
func process_start(now: int) -> void:
	_cur_physics = (now - _phys) / 1000.0 if _phys >= 0 else 0.0
	_phys = -1
	_proc = now


## Rendering is about to start: the frame's CPU work before drawing is done.
func pre_draw(now: int) -> void:
	if _proc < 0:
		return
	last = { "physics": _cur_physics, "process": (now - _proc) / 1000.0 }
	_proc = -1
	for k: String in last:
		smooth[k] = float(last[k]) if frames == 0 else lerpf(float(smooth[k]), float(last[k]), 0.1)
	frames += 1
