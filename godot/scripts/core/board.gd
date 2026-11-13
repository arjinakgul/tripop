class_name Board
extends RefCounted
## Pure game logic — no nodes, no timers, no animation callbacks.
##
## Every public entry point resolves the game synchronously and returns an
## ordered list of *events*. The view replays that list as a tween timeline.
##
## This is the main structural change from the Flutter/Flame original, where the
## state machine was driven by animation `onComplete` callbacks: a dropped or
## re-entrant callback could leave `isAnimating` stuck true and wedge the game.
## Here the logic can never wait on a frame, so it cannot deadlock, and it is
## fully testable headlessly.

# --- Event types -------------------------------------------------------------
const E_SELECT := "select"
const E_DESELECT := "deselect"
const E_BLOCKED := "blocked"          ## tapped a full column — shake it
const E_MOVE := "move"
const E_POP := "pop"                  ## matched boxes removed
const E_SPECIAL_POP := "special_pop"  ## boxes removed by a special effect
const E_SETTLE := "settle"            ## survivors fall into their new slots
const E_SCORE := "score"
const E_COMBO := "combo"
const E_ALL_CLEAR := "all_clear"
const E_FREEZE := "freeze"
const E_ROW_ADD := "row_add"
const E_GAME_OVER := "game_over"

# --- Configuration -----------------------------------------------------------
var column_count: int
var color_count: int

# --- Board state -------------------------------------------------------------
## columns[c][r] — index 0 is the BOTTOM of the column, last is the top.
var columns: Array = []
var score := 0
var high_score := 0
var total_rows_added := 0
var selected_column: int = -1
var chain_count := 0
var is_game_over := false
## The rewarded second chance is spent once per run.
var has_used_continue := false

var _consecutive_match_streak := 0
var _is_player_move := false
var _pending_row_add := false
var _rng := RandomNumberGenerator.new()
var _events: Array[Dictionary] = []

func _init(p_column_count: int = 3, p_color_count: int = 3, seed_value: int = -1) -> void:
	column_count = p_column_count
	color_count = clampi(p_color_count, 3, GameConfig.MAX_COLORS)
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

# =============================================================================
# Queries
# =============================================================================

func column_height(c: int) -> int:
	return columns[c].size()

func is_column_full(c: int) -> bool:
	return columns[c].size() >= GameConfig.MAX_COLUMN_HEIGHT

func is_column_empty(c: int) -> bool:
	return columns[c].is_empty()

func is_column_warning(c: int) -> bool:
	return columns[c].size() >= GameConfig.WARNING_THRESHOLD

func is_board_empty() -> bool:
	for c in column_count:
		if not columns[c].is_empty():
			return false
	return true

func box_at(c: int, r: int) -> BoxData:
	return columns[c][r]

func time_bar_duration() -> float:
	return GameConfig.get_time_bar_duration(total_rows_added)

func consume_pending_row_add() -> bool:
	if _pending_row_add:
		_pending_row_add = false
		return true
	return false

# =============================================================================
# Lifecycle
# =============================================================================

## Clears the board and deals the opening rows. Returns the starting layout.
func start() -> void:
	columns = []
	for _c in column_count:
		columns.append([])
	score = 0
	total_rows_added = 0
	selected_column = -1
	chain_count = 0
	_consecutive_match_streak = 0
	_is_player_move = false
	_pending_row_add = false
	is_game_over = false
	has_used_continue = false
	for _i in GameConfig.INITIAL_ROWS:
		_deal_row_without_matches()

func can_continue() -> bool:
	return is_game_over and not has_used_continue

## Second chance: takes the top CONTINUE_ROWS_CLEARED boxes off every column and
## puts the run back in play with its score intact. Returns the removed cells
## (pre-removal indices, like a pop event) so the view can animate them away, or
## an empty list if the run cannot be continued.
##
## What is left of each column is a prefix of a settled column, so it cannot
## contain a match — no cascade to resolve.
func continue_run() -> Array:
	var removed: Array = []
	if not can_continue():
		return removed
	has_used_continue = true
	for c in column_count:
		var keep: int = maxi(columns[c].size() - GameConfig.CONTINUE_ROWS_CLEARED, 0)
		for r in range(keep, columns[c].size()):
			var box: BoxData = columns[c][r]
			removed.append({"col": c, "row": r, "uid": box.uid,
				"color": box.color_id, "special": box.special})
		columns[c].resize(keep)
	selected_column = -1
	chain_count = 0
	_consecutive_match_streak = 0
	_is_player_move = false
	_pending_row_add = false
	is_game_over = false
	return removed

func _deal_row_without_matches() -> void:
	# Pick colors for the whole row first, judging each against the board as it
	# stands *before* the row lands — same as the Dart original.
	var row_colors: Array[int] = []
	for c in column_count:
		var color_id := 0
		var attempts := 0
		while true:
			color_id = _rng.randi_range(0, color_count - 1)
			attempts += 1
			if not _would_create_match(c, color_id) or attempts >= 20:
				break
		row_colors.append(color_id)
	for c in column_count:
		columns[c].append(BoxData.new(row_colors[c]))

func _would_create_match(c: int, color_id: int) -> bool:
	var col: Array = columns[c]
	if col.size() < GameConfig.MATCH_REQUIRED - 1:
		return false
	var consecutive := 0
	for i in range(col.size() - 1, -1, -1):
		if col[i].color_id == color_id:
			consecutive += 1
			if consecutive >= GameConfig.MATCH_REQUIRED - 1:
				return true
		else:
			break
	return false

# =============================================================================
# Player input
# =============================================================================

## Handles a tap on `c`. Returns the full event timeline for it.
func tap_column(c: int) -> Array[Dictionary]:
	_events = []
	if is_game_over:
		return _events
	if selected_column == -1:
		if columns[c].is_empty():
			return _events
		selected_column = c
		_emit({"t": E_SELECT, "col": c})
	elif selected_column == c:
		selected_column = -1
		_emit({"t": E_DESELECT, "col": c})
	else:
		_move_box(selected_column, c)
	return _events

func _move_box(from_col: int, to_col: int) -> void:
	# Target full: shake it and keep the current selection, matching the original.
	if is_column_full(to_col):
		_emit({"t": E_BLOCKED, "col": to_col})
		return

	selected_column = -1

	# The selected column can empty out between the two taps — a pushed-in row
	# can cascade its contents away while the selection still points at it.
	# Dropping this guard crashes on pop_back(); the soak test found it.
	if columns[from_col].is_empty():
		return

	var box: BoxData = columns[from_col].pop_back()
	columns[to_col].append(box)
	_emit({
		"t": E_MOVE, "from": from_col, "to": to_col,
		"uid": box.uid, "to_row": columns[to_col].size() - 1,
	})

	chain_count = 0
	_is_player_move = true
	_resolve_matches()

# =============================================================================
# Time bar expiry
# =============================================================================

## Pushes a new row in from the bottom. Returns the event timeline.
func add_row() -> Array[Dictionary]:
	_events = []
	if is_game_over:
		return _events
	_add_row_internal()
	return _events

func _add_row_internal() -> void:
	for c in column_count:
		if is_column_full(c):
			_trigger_game_over()
			return

	total_rows_added += 1
	var new_cells: Array = []
	for c in column_count:
		var color_id := _rng.randi_range(0, color_count - 1)
		var box := BoxData.new(color_id, _roll_special())
		columns[c].push_front(box)
		# Carry the box itself: the view replays this event after the board has
		# already resolved the whole cascade, so it cannot look the box up by
		# index any more.
		new_cells.append({
			"col": c, "uid": box.uid, "color": color_id,
			"special": box.special, "box": box,
		})
	_emit({"t": E_ROW_ADD, "cells": new_cells})

	# A pushed-in row never feeds the consecutive-move streak.
	_is_player_move = false
	chain_count = 0
	_resolve_matches()

	for c in column_count:
		if columns[c].size() > GameConfig.MAX_COLUMN_HEIGHT:
			_trigger_game_over()
			return

func _roll_special() -> int:
	if total_rows_added < GameConfig.SPECIAL_MIN_ROWS_ADDED:
		return GameConfig.SpecialType.NONE
	if _rng.randf() >= GameConfig.SPECIAL_SPAWN_CHANCE:
		return GameConfig.SpecialType.NONE
	var roll := _rng.randf()
	var cumulative := 0.0
	for entry in GameConfig.SPECIAL_WEIGHTS:
		cumulative += float(entry[1])
		if roll < cumulative:
			return int(entry[0])
	return GameConfig.SpecialType.NONE

# =============================================================================
# Match resolution
# =============================================================================

## Finds runs, scores them, removes them, applies specials, settles, repeats.
## Fully synchronous — the whole cascade resolves before this returns.
func _resolve_matches() -> void:
	# Bounded loop: every pass removes at least MATCH_REQUIRED boxes, so a real
	# cascade terminates long before the guard. The guard exists so that a future
	# rule change can never turn this into a hang.
	var guard := 0
	while guard < 256:
		guard += 1
		var matches := _find_matches()

		if matches.is_empty():
			_finish_cascade()
			return

		chain_count += 1
		_score_matches(matches)
		_remove_matched(matches)

		# Loop instead of recursing: the cascade continues with the settled board.
	push_error("Board._resolve_matches hit its iteration guard — cascade did not settle.")
	_finish_cascade()

func _find_matches() -> Dictionary:
	var matches := {}
	for c in column_count:
		var col: Array = columns[c]
		if col.size() < GameConfig.MATCH_REQUIRED:
			continue
		var start := 0
		while start < col.size():
			var end := start
			var color_id: int = col[start].color_id
			while end + 1 < col.size() and col[end + 1].color_id == color_id:
				end += 1
			if end - start + 1 >= GameConfig.MATCH_REQUIRED:
				if not matches.has(c):
					matches[c] = []
				for i in range(start, end + 1):
					matches[c].append(i)
			start = end + 1
	return matches

func _score_matches(matches: Dictionary) -> void:
	var total := 0
	for c in matches:
		var match_size: int = matches[c].size()
		total += GameConfig.BASE_MATCH_SCORE \
			+ GameConfig.EXTRA_BOX_BONUS * maxi(0, match_size - GameConfig.MATCH_REQUIRED)
	total *= maxi(1, chain_count)
	_add_score(total)

func _remove_matched(matches: Dictionary) -> void:
	# Capture specials *before* removal — their column/row refer to pre-removal indices.
	var triggered := _collect_specials(matches)
	var popped := _describe_cells(matches)
	_delete_cells(matches)
	_emit({"t": E_POP, "cells": popped, "chain": chain_count})

	if not triggered.is_empty():
		_apply_specials(triggered)

	_emit({"t": E_SETTLE})

func _collect_specials(cells: Dictionary) -> Array:
	var out: Array = []
	for c in cells:
		for r in cells[c]:
			if r < columns[c].size() and columns[c][r].is_special():
				var entry := {"type": columns[c][r].special, "col": c, "row": r}
				if entry["type"] == GameConfig.SpecialType.ROW_BOMB:
					# Note the row-mates now, while they are all still standing.
					# The blast resolves after the triggering match has cleared,
					# by which point the level index no longer means what it did.
					entry["victims"] = _uids_at_level(r)
				out.append(entry)
	return out

## The boxes standing at `level` this instant — at most one per column, and none
## for a column too short to reach it.
func _uids_at_level(level: int) -> Array:
	var uids: Array = []
	for c in column_count:
		if level < columns[c].size():
			uids.append(columns[c][level].uid)
	return uids

func _describe_cells(cells: Dictionary) -> Array:
	var out: Array = []
	for c in cells:
		for r in cells[c]:
			if r < columns[c].size():
				var box: BoxData = columns[c][r]
				out.append({
					"col": c, "row": r, "uid": box.uid,
					"color": box.color_id, "special": box.special,
				})
	return out

func _delete_cells(cells: Dictionary) -> void:
	for c in cells:
		var rows: Array = cells[c].duplicate()
		rows.sort()
		rows.reverse()
		for r in rows:
			if r < columns[c].size():
				columns[c].remove_at(r)

# =============================================================================
# Special effects
# =============================================================================

func _apply_specials(specials: Array) -> void:
	var guard := 0
	var queue := specials
	while not queue.is_empty() and guard < 32:
		guard += 1
		var removals := {}
		var kinds: Array[int] = []

		for s in queue:
			var kind: int = s["type"]
			kinds.append(kind)
			match kind:
				GameConfig.SpecialType.COLUMN_BOMB:
					_apply_column_bomb(s["col"], removals)
				GameConfig.SpecialType.ROW_BOMB:
					_apply_row_bomb(s.get("victims", []), removals)
				GameConfig.SpecialType.TIME_FREEZER:
					_emit({"t": E_FREEZE, "duration": GameConfig.TIME_FREEZER_DURATION})
				GameConfig.SpecialType.ROW_REMOVER:
					_apply_row_remover(removals)
				GameConfig.SpecialType.ROW_ADDER:
					_pending_row_add = true
			if kind != GameConfig.SpecialType.ROW_ADDER:
				_add_score(GameConfig.SPECIAL_EFFECT_SCORE)

		if removals.is_empty():
			return

		# Specials caught in this blast chain into the next pass.
		var chained := _collect_specials(removals)
		var popped := _describe_cells(removals)
		_delete_cells(removals)
		_emit({"t": E_SPECIAL_POP, "cells": popped, "kinds": kinds})
		queue = chained

func _apply_column_bomb(c: int, removals: Dictionary) -> void:
	if columns[c].is_empty():
		return
	# Assignment, not merge — mirrors the original's `removals[c] = ...`.
	var all_rows: Array = []
	for i in columns[c].size():
		all_rows.append(i)
	removals[c] = all_rows

## Clears the boxes that were standing at the same level as the bomb, counting
## rows up from the floor.
##
## Targets are matched by identity rather than by index. Two things went wrong
## when this worked from the level number alone: it clamped the index into each
## column's range, so a column too short to reach the level lost its top box as
## though the blast bent to find a victim; and because the triggering match is
## cleared before the blast resolves, the index in the bomb's own column had
## already come to mean a box that fell down into the gap, which then popped for
## no visible reason. Boxes already destroyed are simply not found.
func _apply_row_bomb(victims: Array, removals: Dictionary) -> void:
	if victims.is_empty():
		return
	for c in column_count:
		for r in columns[c].size():
			if not victims.has(columns[c][r].uid):
				continue
			if not removals.has(c):
				removals[c] = []
			if not removals[c].has(r):
				removals[c].append(r)

func _apply_row_remover(removals: Dictionary) -> void:
	for c in column_count:
		if columns[c].size() > 0:
			if not removals.has(c):
				removals[c] = []
			if not removals[c].has(0):
				removals[c].append(0)

# =============================================================================
# Cascade end
# =============================================================================

func _finish_cascade() -> void:
	if _is_player_move:
		if chain_count > 0:
			# Every wave counts, not just the move that started them. A move whose
			# cascade pops three times advances the combo by three: those pops are
			# the player's doing even though they did not tap for each one.
			_consecutive_match_streak += chain_count
			if _consecutive_match_streak >= 2:
				var bonus: int = GameConfig.BASE_MATCH_SCORE * (_consecutive_match_streak - 1)
				_add_score(bonus)
				_emit({"t": E_COMBO, "count": _consecutive_match_streak, "bonus": bonus})
		else:
			_consecutive_match_streak = 0
		_is_player_move = false

	if is_board_empty():
		_add_score(GameConfig.ALL_CLEAR_BONUS)
		_emit({"t": E_ALL_CLEAR, "bonus": GameConfig.ALL_CLEAR_BONUS})

	chain_count = 0

func _add_score(delta: int) -> void:
	if delta == 0:
		return
	score += delta
	_emit({"t": E_SCORE, "value": score, "delta": delta})

func _trigger_game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	if score > high_score:
		high_score = score
	_emit({"t": E_GAME_OVER, "score": score, "high_score": high_score})

func _emit(event: Dictionary) -> void:
	_events.append(event)

# =============================================================================
# Debug helper — a compact text view of the board, bottom row last.
# =============================================================================
func to_debug_string() -> String:
	var lines: Array[String] = []
	var tallest := 0
	for c in column_count:
		tallest = maxi(tallest, columns[c].size())
	for r in range(tallest - 1, -1, -1):
		var parts: Array[String] = []
		for c in column_count:
			if r < columns[c].size():
				var b: BoxData = columns[c][r]
				parts.append(("%d%s" % [b.color_id, "*" if b.is_special() else " "]))
			else:
				parts.append("  ")
		lines.append(" ".join(parts))
	return "\n".join(lines)
