extends TestCase
## Setup, selection and movement rules.

func test_start_deals_initial_rows() -> void:
	var b := Board.new(3, 3, 7)
	b.start()
	eq(b.columns.size(), 3, "three columns")
	for c in 3:
		eq(b.columns[c].size(), GameConfig.INITIAL_ROWS, "column %d starts with 3 boxes" % c)
	eq(b.score, 0, "score starts at zero")

func test_initial_deal_never_starts_with_a_match() -> void:
	# The opening board must be inert: no free points before the player moves.
	for seed_value in range(60):
		var b := Board.new(3, 3, seed_value)
		b.start()
		eq(b._find_matches().size(), 0, "seed %d dealt a pre-made match" % seed_value)

func test_initial_deal_holds_for_wider_boards() -> void:
	for seed_value in range(25):
		for cols in [4, 5]:
			for colors in [3, 4, 5]:
				var b := Board.new(cols, colors, seed_value)
				b.start()
				eq(b._find_matches().size(), 0,
					"seed %d, %d cols, %d colors dealt a match" % [seed_value, cols, colors])

func test_tap_selects_then_deselects() -> void:
	var b := board_from([[0, 1], [2], [1]])
	var e1 := b.tap_column(0)
	eq(b.selected_column, 0, "first tap selects")
	eq(event_types(e1), ["select"], "emits a select event")
	var e2 := b.tap_column(0)
	eq(b.selected_column, -1, "second tap on the same column deselects")
	eq(event_types(e2), ["deselect"], "emits a deselect event")

func test_tap_on_empty_column_does_nothing() -> void:
	var b := board_from([[], [2], [1]])
	var e := b.tap_column(0)
	eq(b.selected_column, -1, "empty column cannot be selected")
	eq(e.size(), 0, "no events")

func test_move_transfers_the_top_box() -> void:
	var b := board_from([[0, 1, 2], [3], [4]])
	b.tap_column(0)
	var e := b.tap_column(1)
	eq(colors_of(b, 0), [0, 1], "source loses its top box")
	eq(colors_of(b, 1), [3, 2], "target gains it on top")
	eq(b.selected_column, -1, "selection clears after a move")
	ok(count_events(e, "move") == 1, "emits one move event")

func test_move_into_a_full_column_is_blocked_and_keeps_selection() -> void:
	var full: Array = []
	for _i in GameConfig.MAX_COLUMN_HEIGHT:
		full.append(0)
	# Alternate colors in the source so nothing matches by accident.
	var b := board_from([[1, 2, 1], full, [3]])
	b.tap_column(0)
	var e := b.tap_column(1)
	eq(event_types(e), ["blocked"], "emits blocked")
	eq(b.columns[1].size(), GameConfig.MAX_COLUMN_HEIGHT, "target is unchanged")
	eq(colors_of(b, 0), [1, 2, 1], "source is unchanged")
	eq(b.selected_column, 0, "selection survives a blocked move, as in the original")

func test_column_state_queries() -> void:
	var thirteen: Array = []
	for i in GameConfig.WARNING_THRESHOLD:
		thirteen.append(i % 2)
	var b := board_from([[], [0], thirteen])
	ok(b.is_column_empty(0), "empty column reports empty")
	ok(not b.is_column_empty(1), "non-empty column does not")
	ok(b.is_column_warning(2), "13 boxes trips the warning threshold")
	ok(not b.is_column_warning(1), "1 box does not")
	ok(not b.is_column_full(2), "13 boxes is not full")

func test_board_empty_detection() -> void:
	eq(board_from([[], [], []]).is_board_empty(), true, "all empty")
	eq(board_from([[], [1], []]).is_board_empty(), false, "one box is not empty")

func test_time_bar_duration_curve() -> void:
	var b := Board.new(3, 3, 1)
	b.total_rows_added = 0
	near(b.time_bar_duration(), 4.0, 0.001, "opening pace")
	b.total_rows_added = 9
	near(b.time_bar_duration(), 4.0, 0.001, "below the first threshold")
	b.total_rows_added = 10
	near(b.time_bar_duration(), 3.2, 0.001, "first step")
	b.total_rows_added = 25
	near(b.time_bar_duration(), 2.5, 0.001, "third step holds until 30")
	b.total_rows_added = 40
	near(b.time_bar_duration(), 1.5, 0.001, "floor")
	b.total_rows_added = 500
	near(b.time_bar_duration(), 1.5, 0.001, "never drops below the floor")

func test_moving_from_a_column_that_emptied_under_the_selection() -> void:
	# Select a column, then let a pushed-in row cascade its contents away before
	# the second tap lands. The move must be a no-op, not a crash.
	var b := board_from([[0, 0], [5, 6], [7, 8]])
	b.tap_column(0)
	eq(b.selected_column, 0, "column 0 is selected")
	b.columns[0].clear()          # stand-in for a cascade that emptied it
	var e := b.tap_column(1)
	eq(b.selected_column, -1, "the selection clears")
	eq(count_events(e, "move"), 0, "nothing moved")
	eq(colors_of(b, 1), [5, 6], "the target is untouched")
