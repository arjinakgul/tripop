extends Node
## Ads: one rewarded placement (a second chance at game over) and a paced
## interstitial between runs.
##
## The game only ever talks to this node. The SDK lives behind a backend object
## that is loaded on a phone when the AdMob plugin is installed; everywhere else
## (desktop, the editor, the test runs) there is no backend, `available` is
## false, the continue button is not offered and interstitials are a no-op. So a
## missing or broken ad SDK can never block play.
##
## A backend is any object with:
##     signal rewarded_ready_changed()
##     func start() -> void
##     func is_rewarded_ready() -> bool
##     func show_rewarded() -> bool          # awaitable; true if reward earned
##     func is_interstitial_ready() -> bool
##     func show_interstitial() -> void      # awaitable; returns on dismissal
##     func has_privacy_options() -> bool
##     func show_privacy_options() -> void

signal rewarded_ready_changed()

const BACKEND_SCRIPT := "res://scripts/ads/admob_backend.gd"
const PLUGIN_MARKER := "res://addons/admob/plugin.cfg"

var _backend: Object = null
var _showing := false
var _was_muted := false

var available: bool:
	get: return _backend != null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_name() in ["iOS", "Android"] and ResourceLoader.exists(BACKEND_SCRIPT) \
			and FileAccess.file_exists(PLUGIN_MARKER):
		var script: GDScript = load(BACKEND_SCRIPT)
		if script != null:
			var backend: Node = script.new()
			add_child(backend)
			set_backend(backend)

## Also the seam the tests use to drive the ad flows without an SDK.
func set_backend(backend: Object) -> void:
	_backend = backend
	if _backend == null:
		return
	_backend.rewarded_ready_changed.connect(func() -> void: rewarded_ready_changed.emit())
	_backend.start()
	rewarded_ready_changed.emit()

func is_rewarded_ready() -> bool:
	return _backend != null and not _showing and _backend.is_rewarded_ready()

## Shows the rewarded ad. Resolves true only if the reward was earned.
func show_rewarded() -> bool:
	if not is_rewarded_ready():
		return false
	_begin_show()
	var earned: bool = await _backend.show_rewarded()
	_end_show()
	return earned

## Shows an interstitial if the pacing rules allow one and one is loaded.
## Always safe to await: resolves immediately when nothing is shown.
func maybe_show_interstitial(used_continue: bool) -> void:
	if _backend == null or _showing:
		return
	var now := int(Time.get_unix_time_from_system())
	if not should_show_interstitial(Storage.games_played, now,
			Storage.last_interstitial_at, used_continue):
		return
	if not _backend.is_interstitial_ready():
		return
	_begin_show()
	await _backend.show_interstitial()
	_end_show()
	Storage.record_interstitial_shown(int(Time.get_unix_time_from_system()))

## Pacing, kept pure so it can be tested: every Nth finished run, never within
## the minimum interval of the last one, and never on a run where the player
## already watched a rewarded ad.
static func should_show_interstitial(games_played: int, now: int, last_shown_at: int,
		used_continue: bool) -> bool:
	if used_continue:
		return false
	if games_played <= 0 or games_played % GameConfig.INTERSTITIAL_EVERY_N_RUNS != 0:
		return false
	# A clock set backwards must not lock interstitials out forever, hence abs.
	return absi(now - last_shown_at) >= GameConfig.INTERSTITIAL_MIN_INTERVAL_SEC

func has_privacy_options() -> bool:
	return _backend != null and _backend.has_privacy_options()

func show_privacy_options() -> void:
	if _backend != null:
		_backend.show_privacy_options()

## The game's own sound must not play over an ad's.
func _begin_show() -> void:
	_showing = true
	var master := AudioServer.get_bus_index("Master")
	_was_muted = AudioServer.is_bus_mute(master)
	AudioServer.set_bus_mute(master, true)

func _end_show() -> void:
	_showing = false
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _was_muted)
