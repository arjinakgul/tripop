extends TestCase
## Run detection, gravity and cascades.

func test_three_in_a_column_pops() -> void:
	var b := board_from([[1, 0, 0], [0], [2]])
	b.tap_column(1)
	var e := b.tap_column(0)
	eq(colors_of(b, 0), [1], "the run cleared, the odd box stayed")
	eq(count_events(e, "pop"), 1, "one pop")
	eq(first_event(e, "pop")["cells"].size(), 3, "three boxes popped")

func test_two_in_a_column_does_not_pop() -> void:
	var b := board_from([[1, 0], [0], [2]])
	b.tap_column(1)
	b.tap_column(0)
	eq(colors_of(b, 0), [1, 0, 0], "two of a kind is not a match")

func test_only_vertical_runs_count() -> void:
	# Same color across all three columns is not a match — runs are per column.
	var b := board_from([[0], [0], [0]])
	eq(b._find_matches().size(), 0, "horizontal alignment is not a match")

func test_longer_run_clears_entirely() -> void:
	var b := board_from([[0, 0, 0, 0], [0], [1]])
	b.tap_column(1)
	b.tap_column(0)
	eq(colors_of(b, 0), [], "a run of five clears in one go")

func test_gravity_closes_the_gap() -> void:
	# Boxes only ever land on TOP of a column, so the only way to open a gap in
	# the middle is for two separated runs to pop at once. Here the 0-run and the
	# 1-run both clear, and the 9 and 2 that sandwiched them must close up.
	var b := board_from([[9, 0, 0, 0, 2, 1, 1], [1], [8]])
	b.tap_column(1)
	b.tap_column(0)
	eq(colors_of(b, 0), [9, 2], "survivors keep their order and sit on the floor")

func test_cascade_chains() -> void:
	# Wave 1 clears the 0-run and the 2-run; that leaves the three 1s that had
	# been separated by them adjacent, so wave 2 clears those too.
	var b := board_from([[1, 1, 0, 0, 0, 1, 2, 2], [2], [8]])
	b.tap_column(1)
	var e := b.tap_column(0)
	eq(colors_of(b, 0), [], "both the match and the cascade cleared")
	eq(count_events(e, "pop"), 2, "two pop waves")
	eq(first_event(e, "pop")["chain"], 1, "first wave is chain 1")
	eq(count_events(e, "all_clear"), 0, "column 2 still holds a box, so no All Clear")

func test_two_columns_pop_together() -> void:
	var b := board_from([[0, 0, 0], [1, 1, 1], [2]])
	var e := b.tap_column(0)  # just selects; board already has matches staged
	eq(e.size(), 1, "selection alone resolves nothing")
	# Resolve directly: both columns are matched.
	var matches := b._find_matches()
	eq(matches.size(), 2, "both columns report a match")
	eq(matches[0].size(), 3, "column 0 has three matched rows")

func test_disjoint_runs_in_one_column() -> void:
	# 0,0,0 at the bottom and 1,1,1 on top with a 2 between them.
	var b := board_from([[0, 0, 0, 2, 1, 1, 1]])
	var matches := b._find_matches()
	eq(matches.size(), 1, "one column reported")
	eq(matches[0].size(), 6, "both runs are collected into the same column entry")

func test_settle_event_follows_every_pop() -> void:
	var b := board_from([[1, 0, 0], [0], [2]])
	b.tap_column(1)
	var e := b.tap_column(0)
	eq(count_events(e, "settle"), count_events(e, "pop"), "each pop wave settles once")

func test_move_that_makes_no_match_leaves_the_board_alone() -> void:
	var b := board_from([[0, 1], [2], [3]])
	var e := b.tap_column(0)
	e = b.tap_column(1)
	eq(colors_of(b, 0), [0], "source shrank")
	eq(colors_of(b, 1), [2, 1], "target grew")
	eq(count_events(e, "pop"), 0, "nothing popped")
	eq(b.score, 0, "no score")
