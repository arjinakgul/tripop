extends Node
## Sound effects. A fixed pool of players is created up front so that firing a
## sound never allocates — the Flame version created a player per call, which is
## a plausible contributor to the hitches on older devices.

const POOL_SIZE := 12

const CLIPS := {
	"tap": "res://assets/audio/tap.wav",
	"deselect": "res://assets/audio/deselect.wav",
	"drop": "res://assets/audio/drop.wav",
	"pop": "res://assets/audio/pop.wav",
	"combo": "res://assets/audio/combo.wav",
	"special": "res://assets/audio/special.wav",
	"row_add": "res://assets/audio/row_add.wav",
	"warning": "res://assets/audio/warning.wav",
	"game_over": "res://assets/audio/game_over.wav",
}

const VOLUMES := {
	"tap": 0.5, "deselect": 0.5, "drop": 0.6, "pop": 0.7,
	"combo": 0.7, "special": 0.8, "row_add": 0.5,
	"warning": 0.4, "game_over": 0.8,
}

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in CLIPS:
		var stream: AudioStream = load(CLIPS[key])
		if stream != null:
			_streams[key] = stream
	for _i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		# Keep playing through the pause overlay so UI taps still click.
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_pool.append(player)

## Plays `key`. `gain` scales the clip's base volume (1.0 = as authored).
func play(key: String, gain: float = 1.0, pitch: float = 1.0) -> void:
	if not Storage.sound_enabled:
		return
	if not _streams.has(key):
		return
	var player := _take_player()
	player.stream = _streams[key]
	var linear: float = clampf(float(VOLUMES.get(key, 0.6)) * gain, 0.0, 1.0)
	player.volume_db = linear_to_db(maxf(linear, 0.0001))
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.play()

## Combo stinger — louder and higher the longer the streak, like the original.
func play_combo(streak: int) -> void:
	var gain: float = clampf(0.5 + streak * 0.1, 0.5, 1.0) / 0.7
	play("combo", gain, clampf(1.0 + (streak - 2) * 0.06, 1.0, 1.3))

## Round-robin so a burst of pops layers instead of cutting itself off.
func _take_player() -> AudioStreamPlayer:
	for _i in POOL_SIZE:
		var candidate := _pool[_next]
		_next = (_next + 1) % POOL_SIZE
		if not candidate.playing:
			return candidate
	var fallback := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	return fallback

func stop_all() -> void:
	for player in _pool:
		player.stop()
