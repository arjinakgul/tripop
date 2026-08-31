extends Node
## Global game-feel services: screen shake, hit-stop and haptics.
##
## None of this existed in the Flutter build. Screen shake and hit-stop are the
## two cheapest ways to make a match land harder, and haptics matter for the
## older testers who play with the sound off.

signal shake_requested(strength: float, duration: float)

var _hitstop_until := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## Ask the active camera/canvas to shake. `strength` is in reference pixels.
func shake(strength: float, duration: float = 0.22) -> void:
	shake_requested.emit(strength, duration)

## Freezes the game for a few frames so a big hit reads as impact.
## Uses Engine.time_scale, which leaves `process_mode = ALWAYS` nodes running.
func hit_stop(duration: float = 0.06, scale: float = 0.05) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _hitstop_until:
		return
	_hitstop_until = now + duration
	Engine.time_scale = scale
	# Unscaled wait: a SceneTreeTimer created with process_always ignores time_scale.
	var timer := get_tree().create_timer(duration, true, false, true)
	await timer.timeout
	Engine.time_scale = 1.0

func light_tap() -> void:
	_vibrate(0.035, 0.35)

func medium_tap() -> void:
	_vibrate(0.06, 0.6)

func heavy_tap() -> void:
	_vibrate(0.12, 1.0)

func _vibrate(duration: float, amplitude: float) -> void:
	if not Storage.haptics_enabled:
		return
	if OS.get_name() in ["iOS", "Android"]:
		Input.vibrate_handheld(int(duration * 1000.0), amplitude)

func reset() -> void:
	Engine.time_scale = 1.0
	_hitstop_until = 0.0
