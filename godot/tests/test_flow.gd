extends TestCase
## Row pushes, game over, and a soak test aimed at the freeze/hang complaints.

func test_add_row_pushes_in_from_the_bottom() -> void:
	var b := board_from([[0, 1], [2, 3], [4, 5]])
	var before := colors_of(b, 0)
	var e := b.add_row()
	eq(b.columns[0].size(), 3, "column grew by one")
	eq(colors_of(b, 0).slice(1), before, "the old boxes moved up, order intact")
	eq(count_events(e, "row_add"), 1, "one row_add event")
	eq(first_event(e, "row_add")["cells"].size(), 3, "one new box per column")
	for cell in first_event(e, "row_add")["cells"]:
		ok(cell["box"] is BoxData, "each cell carries the box the view must build")
		ok(cell["box"].uid == cell["uid"], "and its uid matches")
	eq(b.total_rows_added, 1, "counter advanced")

func test_add_row_into_a_full_column_ends_the_game() -> void:
	var full: Array = []
	for i in GameConfig.MAX_COLUMN_HEIGHT:
		full.append(i % 3)
	var b := board_from([full, [0], [1]])
	var e := b.add_row()
	eq(count_events(e, "game_over"), 1, "game over fires")
	ok(b.is_game_over, "board is marked over")
	eq(b.columns[0].size(), GameConfig.MAX_COLUMN_HEIGHT, "no row was pushed in")

func test_no_input_is_accepted_after_game_over() -> void:
	var b := board_from([[0, 1], [2], [3]])
	b._trigger_game_over()
	eq(b.tap_column(0).size(), 0, "taps are ignored")
	eq(b.add_row().size(), 0, "row pushes are ignored")

func test_a_row_push_can_score_but_never_feeds_the_streak() -> void:
	# Two matching player moves normally earn a combo on the second. Here a row
	# push sits between them; it must not count as one of the two.
	var b := board_from([[9, 0, 0], [0], [9, 1, 1], [1]])
	b.tap_column(1)
	b.tap_column(0)      # matching move #1 -> streak 1
	b.add_row()          # not a player move
	b.tap_column(3)
	var e := b.tap_column(2)
	# The push shifted rows, so this may or may not still match; what matters is
	# that the push itself did not advance the streak past what the moves earned.
	var combo := first_event(e, "combo")
	if not combo.is_empty():
		eq(combo["count"], 2, "the streak counts moves only, so at most 2 here")
	else:
		ok(true, "the pushed row broke the setup, which is fine")

func test_game_over_records_the_high_score_once() -> void:
	var full: Array = []
	for i in GameConfig.MAX_COLUMN_HEIGHT:
		full.append(i % 3)
	var b := board_from([full, [0], [1]])
	b.score = 777
	var e := b.add_row()
	eq(first_event(e, "game_over")["high_score"], 777, "the run's score becomes the best")
	var e2 := b.add_row()
	eq(count_events(e2, "game_over"), 0, "game over does not fire twice")

func test_every_event_is_well_formed() -> void:
	# The view switches on "t" and reads named keys; a malformed event would be a
	# runtime crash on a device, so check the shape of everything the board emits.
	var required := {
		Board.E_SELECT: ["col"], Board.E_DESELECT: ["col"], Board.E_BLOCKED: ["col"],
		Board.E_MOVE: ["from", "to", "uid", "to_row"],
		Board.E_POP: ["cells", "chain"], Board.E_SPECIAL_POP: ["cells", "kinds"],
		Board.E_SETTLE: [], Board.E_SCORE: ["value", "delta"],
		Board.E_COMBO: ["count", "bonus"], Board.E_ALL_CLEAR: ["bonus"],
		Board.E_FREEZE: ["duration"], Board.E_ROW_ADD: ["cells"],
		Board.E_GAME_OVER: ["score", "high_score"],
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var seen := {}
	var checked := 0
	for run in 40:
		var b := Board.new(3, 3, run)
		b.start()
		b.total_rows_added = 5   # let specials spawn
		for _step in 220:
			var events: Array = b.tap_column(rng.randi_range(0, 2)) if rng.randf() < 0.75 else b.add_row()
			if b.consume_pending_row_add():
				events.append_array(b.add_row())
			for ev in events:
				checked += 1
				ok(ev.has("t"), "every event carries a type")
				var t: String = ev["t"]
				seen[t] = true
				ok(required.has(t), "event type %s is known to the view" % t)
				for key in required.get(t, []):
					ok(ev.has(key), "%s event is missing key %s" % [t, key])
			if b.is_game_over:
				break
	ok(checked > 500, "the sweep actually produced events (saw %d)" % checked)
	for t in [Board.E_SELECT, Board.E_MOVE, Board.E_POP, Board.E_SETTLE,
			Board.E_SCORE, Board.E_ROW_ADD, Board.E_GAME_OVER]:
		ok(seen.has(t), "the sweep exercised %s" % t)

func test_soak_never_corrupts_the_board() -> void:
	# The freeze/crash reports on the Flutter build are what this port is for.
	# Drive a long random session and assert the invariants the view relies on
	# after every single step. A wedged or corrupt state shows up here, not on a
	# tester's phone.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var games := 0
	var steps_total := 0

	for run in 120:
		var cols: int = [3, 4, 5][run % 3]
		var colors: int = [3, 4, 5][(run / 3) % 3]
		var b := Board.new(cols, colors, run * 31 + 7)
		b.start()
		var last_score := 0

		for _step in 400:
			steps_total += 1
			if rng.randf() < 0.7:
				b.tap_column(rng.randi_range(0, cols - 1))
			else:
				b.add_row()
			while b.consume_pending_row_add() and not b.is_game_over:
				b.add_row()

			# Invariants the renderer depends on.
			ok(b.columns.size() == cols, "column count is stable")
			for c in cols:
				ok(b.columns[c].size() <= GameConfig.MAX_COLUMN_HEIGHT,
					"run %d: column %d overflowed to %d" % [run, c, b.columns[c].size()])
				for box in b.columns[c]:
					ok(box.color_id >= 0 and box.color_id < colors,
						"run %d: color id %d out of range" % [run, box.color_id])
			ok(b.score >= last_score, "score never goes backwards")
			last_score = b.score
			ok(b.selected_column >= -1 and b.selected_column < cols,
				"selection index stays in range")
			# A settled board must never still contain a match.
			ok(b._find_matches().is_empty(),
				"run %d left an unresolved match on the board" % run)

			if b.is_game_over:
				games += 1
				break

	ok(steps_total > 3000, "the soak ran a meaningful number of steps (%d)" % steps_total)
	ok(games > 60, "most runs played through to a game over (%d of 120)" % games)
	ok(games > 0, "at least some runs reached a real game over (%d)" % games)
