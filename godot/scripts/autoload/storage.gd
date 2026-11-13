extends Node
## Persistent settings and high score. Replaces the Flutter SharedPreferences
## service with a ConfigFile under user://, which on iOS lands in the app's
## Application Support directory and is included in iCloud/iTunes backups.

## Emitted when a setting changes that requires already-built nodes to be rebuilt.
signal display_settings_changed()

const SAVE_PATH := "user://tripop.cfg"

var high_score: int = 0
var sound_enabled: bool = true
var haptics_enabled: bool = true
## Stamps a distinct shape on every box. Red and green are both in the four
## colour set, which around 8% of men cannot reliably separate.
var colorblind_shapes: bool = false
var theme_id: String = GameTheme.DEFAULT_ID
var ftue_completed: bool = false
## Finished runs, ever. Paces the interstitials.
var games_played: int = 0
## Unix seconds of the last interstitial shown.
var last_interstitial_at: int = 0
var last_column_count: int = GameConfig.COLUMN_COUNT
var last_color_count: int = GameConfig.COLOR_COUNT

var _config := ConfigFile.new()
var _dirty := false
var _flush_timer: SceneTreeTimer = null

func _ready() -> void:
	load_all()

func load_all() -> void:
	var err := _config.load(SAVE_PATH)
	if err != OK:
		# First launch (or an unreadable save) — keep the defaults and write a
		# fresh file so later saves have somewhere to go.
		save_now()
		return
	high_score = _config.get_value("progress", "high_score", 0)
	ftue_completed = _config.get_value("progress", "ftue_completed", false)
	games_played = _config.get_value("progress", "games_played", 0)
	last_interstitial_at = _config.get_value("ads", "last_interstitial_at", 0)
	sound_enabled = _config.get_value("settings", "sound_enabled", true)
	haptics_enabled = _config.get_value("settings", "haptics_enabled", true)
	colorblind_shapes = _config.get_value("settings", "colorblind_shapes", false)
	theme_id = _config.get_value("settings", "theme", GameTheme.DEFAULT_ID)
	last_column_count = _config.get_value("settings", "column_count", GameConfig.COLUMN_COUNT)
	last_color_count = _config.get_value("settings", "color_count", GameConfig.COLOR_COUNT)

func save_now() -> void:
	_config.set_value("progress", "high_score", high_score)
	_config.set_value("progress", "ftue_completed", ftue_completed)
	_config.set_value("progress", "games_played", games_played)
	_config.set_value("ads", "last_interstitial_at", last_interstitial_at)
	_config.set_value("settings", "sound_enabled", sound_enabled)
	_config.set_value("settings", "haptics_enabled", haptics_enabled)
	_config.set_value("settings", "colorblind_shapes", colorblind_shapes)
	_config.set_value("settings", "theme", theme_id)
	_config.set_value("settings", "column_count", last_column_count)
	_config.set_value("settings", "color_count", last_color_count)
	_config.save(SAVE_PATH)
	_dirty = false

## Coalesces rapid setting changes into one disk write a moment later, so a
## toggle spammed on the settings sheet never stutters the frame.
func save_soon() -> void:
	_dirty = true
	if _flush_timer != null:
		return
	_flush_timer = get_tree().create_timer(0.5)
	_flush_timer.timeout.connect(func() -> void:
		_flush_timer = null
		if _dirty:
			save_now()
	)

## Returns true when this run beat the stored best.
func submit_score(score: int) -> bool:
	if score > high_score:
		high_score = score
		save_now()
		return true
	return false

func record_game_played() -> void:
	games_played += 1
	save_soon()

func record_interstitial_shown(unix_seconds: int) -> void:
	last_interstitial_at = unix_seconds
	save_soon()

func complete_ftue() -> void:
	if ftue_completed:
		return
	ftue_completed = true
	save_soon()

func set_sound_enabled(value: bool) -> void:
	sound_enabled = value
	save_soon()

func set_haptics_enabled(value: bool) -> void:
	haptics_enabled = value
	save_soon()

func set_theme_id(value: String) -> void:
	if theme_id == value:
		return
	theme_id = value
	save_soon()

func remember_mode(column_count: int, color_count: int) -> void:
	last_column_count = column_count
	last_color_count = color_count
	save_soon()

func set_colorblind_shapes(value: bool) -> void:
	if colorblind_shapes == value:
		return
	colorblind_shapes = value
	save_soon()
	# Boxes are built once, so anything on screen has to be rebuilt.
	display_settings_changed.emit()

func _notification(what: int) -> void:
	# Flush before the OS suspends or kills us — iOS gives no second chance.
	if what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _dirty:
			save_now()
