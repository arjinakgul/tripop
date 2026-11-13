class_name GameConfig
extends RefCounted
## Tuning constants. Mirrors lib/game/config/game_config.dart 1:1 so the Godot
## build plays identically to the Flutter build the testers already know.

enum BoxColorId { BLUE, RED, YELLOW, GREEN, PURPLE }

enum SpecialType { NONE, COLUMN_BOMB, ROW_BOMB, TIME_FREEZER, ROW_REMOVER, ROW_ADDER }

## How many distinct box colours exist. The colours themselves are per-theme —
## see GameTheme.boxes.
const MAX_COLORS := 5

## The shipped mode. The Board still takes these as parameters so the tests can
## exercise other shapes, but the game only ever builds this one.
const COLUMN_COUNT := 4
const COLOR_COUNT := 4

## Board rules
const MAX_COLUMN_HEIGHT := 16
const MATCH_REQUIRED := 3
const INITIAL_ROWS := 3
const WARNING_THRESHOLD := 13

## Second chance after a rewarded ad: this many boxes come off the top of every
## column, once per run. Same number the Flutter build used.
const CONTINUE_ROWS_CLEARED := 8

## Interstitials: at most one every N finished runs, and never closer together
## than this many seconds. A run that used the rewarded continue skips its turn.
const INTERSTITIAL_EVERY_N_RUNS := 5
const INTERSTITIAL_MIN_INTERVAL_SEC := 90

## Scoring
const BASE_MATCH_SCORE := 100
const EXTRA_BOX_BONUS := 50
const ALL_CLEAR_BONUS := 1000
const SPECIAL_EFFECT_SCORE := 200

## Special box spawning
const SPECIAL_SPAWN_CHANCE := 0.12
const SPECIAL_MIN_ROWS_ADDED := 3
## Ordered to match the Dart Map iteration order — the cumulative roll depends on it.
const SPECIAL_WEIGHTS: Array = [
	[SpecialType.COLUMN_BOMB, 0.25],
	[SpecialType.ROW_BOMB, 0.25],
	[SpecialType.TIME_FREEZER, 0.25],
	[SpecialType.ROW_REMOVER, 0.20],
	[SpecialType.ROW_ADDER, 0.05],
]
const TIME_FREEZER_DURATION := 3.0

## Time bar duration by rows added so far (ascending thresholds)
const TIME_BAR_DURATIONS: Array = [
	[0, 4.0],
	[10, 3.2],
	[20, 2.5],
	[30, 2.0],
	[40, 1.5],
]
const HOLD_SPEED_MULTIPLIER := 4.0

## Animation durations
const MOVE_ANIM := 0.12
const POP_ANIM := 0.18
const GRAVITY_ANIM := 0.08
const PUSH_UP_ANIM := 0.15
const SELECT_ANIM := 0.15

## Special box accent colors
const SPECIAL_COLORS: Dictionary = {
	SpecialType.COLUMN_BOMB: Color("#FF6B6B"),
	SpecialType.ROW_BOMB: Color("#FFBE76"),
	SpecialType.TIME_FREEZER: Color("#74B9FF"),
	SpecialType.ROW_REMOVER: Color("#7BED9F"),
	SpecialType.ROW_ADDER: Color("#FF4757"),
}

## Colourblind shape per colour, in colour-id order. Carried over from the
## symbols the original enums.dart declared but never drew.
enum BoxShape { CIRCLE, TRIANGLE, SQUARE, DIAMOND, STAR }

const BOX_SHAPES: Array[int] = [
	BoxShape.CIRCLE,    # blue
	BoxShape.TRIANGLE,  # red
	BoxShape.SQUARE,    # yellow
	BoxShape.DIAMOND,   # green
	BoxShape.STAR,      # purple
]


static func get_time_bar_duration(total_rows_added: int) -> float:
	var duration: float = TIME_BAR_DURATIONS[0][1]
	for entry in TIME_BAR_DURATIONS:
		if total_rows_added >= int(entry[0]):
			duration = float(entry[1])
	return duration
