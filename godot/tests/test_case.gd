class_name TestCase
extends RefCounted
## Minimal assertion harness. Each test file extends this and defines
## `test_*` methods; the runner discovers and executes them.

var failures: Array[String] = []
var assertions := 0
var _current := ""

func set_current(name: String) -> void:
	_current = name

func ok(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append("%s: %s" % [_current, message])

func eq(actual, expected, message: String = "") -> void:
	assertions += 1
	if actual != expected:
		failures.append("%s: %s\n      expected: %s\n      actual:   %s"
			% [_current, message if message != "" else "values differ",
			   str(expected), str(actual)])

func ne(actual, unexpected, message: String = "") -> void:
	assertions += 1
	if actual == unexpected:
		failures.append("%s: %s (both %s)"
			% [_current, message if message != "" else "values should differ", str(actual)])

func near(actual: float, expected: float, tolerance: float = 0.0001, message: String = "") -> void:
	assertions += 1
	if absf(actual - expected) > tolerance:
		failures.append("%s: %s expected ~%f got %f"
			% [_current, message, expected, actual])

# --- Board construction helpers ---------------------------------------------

## Builds a board from a bottom-up column spec, e.g. [[0,0,1],[2],[]].
## Optional `specials` mirrors the shape and supplies SpecialType per cell.
static func board_from(spec: Array, specials: Array = []) -> Board:
	var b := Board.new(spec.size(), 5, 1)
	b.start()
	b.columns = []
	for c in spec.size():
		var col: Array = []
		for r in spec[c].size():
			var sp: int = GameConfig.SpecialType.NONE
			if c < specials.size() and r < specials[c].size():
				sp = specials[c][r]
			col.append(BoxData.new(spec[c][r], sp))
		b.columns.append(col)
	b.score = 0
	b.total_rows_added = 0
	b.chain_count = 0
	b.selected_column = -1
	b.is_game_over = false
	return b

## Colors of a column, bottom first.
static func colors_of(b: Board, c: int) -> Array:
	var out: Array = []
	for box in b.columns[c]:
		out.append(box.color_id)
	return out

static func event_types(events: Array) -> Array:
	var out: Array = []
	for e in events:
		out.append(e["t"])
	return out

static func count_events(events: Array, type: String) -> int:
	var n := 0
	for e in events:
		if e["t"] == type:
			n += 1
	return n

static func first_event(events: Array, type: String) -> Dictionary:
	for e in events:
		if e["t"] == type:
			return e
	return {}
