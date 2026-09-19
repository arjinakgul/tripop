extends TestCase
## Scoring, chain multipliers, the consecutive-move combo and All Clear.

func test_basic_match_scores_100() -> void:
	var b := board_from([[9, 0, 0], [0], [9]])
	b.tap_column(1)
	b.tap_column(0)
	eq(b.score, GameConfig.BASE_MATCH_SCORE, "a plain three-match is 100")

func test_extra_boxes_add_50_each() -> void:
	var b := board_from([[9, 0, 0, 0, 0], [0], [9]])
	b.tap_column(1)
	b.tap_column(0)
	# Five in a run: 100 + 50 * (5 - 3) = 200.
	eq(b.score, 200, "each box past the third is worth 50")

func test_chain_multiplier_applies_to_later_waves() -> void:
	var b := board_from([[1, 1, 0, 0, 0, 1, 2, 2], [2], [8]])
	b.tap_column(1)
	b.tap_column(0)
	# Wave 1: six boxes in column 0 -> (100 + 50 * 3) * 1 = 250
	# Wave 2: three 1s              -> 100 * 2            = 200
	# Two waves means a combo of 2 -> 100 * (2 - 1)       = 100
	# Column 2 still holds the lone 8, so there is no All Clear.
	eq(b.score, 250 + 200 + 100, "the second wave is doubled by the chain multiplier")

func test_all_clear_bonus() -> void:
	var b := board_from([[9, 0, 0], [0], [9]])
	b.tap_column(1)
	b.tap_column(0)
	ok(not b.is_board_empty(), "board still has boxes, so no All Clear yet")
	eq(count_events(b._events, "all_clear"), 0, "no All Clear event")

	var b2 := board_from([[0, 0], [0]])
	b2.tap_column(1)
	var e := b2.tap_column(0)
	eq(b2.is_board_empty(), true, "board cleared")
	eq(count_events(e, "all_clear"), 1, "All Clear fires")
	eq(b2.score, GameConfig.BASE_MATCH_SCORE + GameConfig.ALL_CLEAR_BONUS, "100 + 1000")

func test_consecutive_matching_moves_build_a_combo() -> void:
	# Two matching moves in a row: the second one earns the x2 combo bonus.
	var b := board_from([[9, 0, 0], [0], [9, 1, 1], [1]])
	b.tap_column(1)
	b.tap_column(0)          # match #1 -> streak 1, no bonus yet
	eq(b.score, 100, "first matching move scores only the match")

	b.tap_column(3)
	var e := b.tap_column(2) # match #2 -> streak 2 -> +100 bonus
	var combo := first_event(e, "combo")
	ok(not combo.is_empty(), "a combo event fires on the second matching move")
	eq(combo["count"], 2, "streak is 2")
	eq(combo["bonus"], 100, "bonus is 100 * (streak - 1)")
	eq(b.score, 100 + 100 + 100, "match + match + combo bonus")

func test_a_non_matching_move_resets_the_streak() -> void:
	var b := board_from([[9, 0, 0], [0], [9, 1, 1], [1], [5], [6]])
	b.tap_column(1)
	b.tap_column(0)          # streak 1
	b.tap_column(4)
	b.tap_column(5)          # dud move -> streak resets to 0
	b.tap_column(3)
	var e := b.tap_column(2) # streak 1 again -> still no bonus
	eq(count_events(e, "combo"), 0, "the streak had to restart")

func test_score_events_report_running_total() -> void:
	var b := board_from([[9, 0, 0], [0], [9]])
	b.tap_column(1)
	var e := b.tap_column(0)
	var s := first_event(e, "score")
	eq(s["value"], 100, "event carries the running total")
	eq(s["delta"], 100, "and the delta")

func test_high_score_updates_on_game_over() -> void:
	var b := board_from([[0, 1, 0]])
	b.score = 4200
	b.high_score = 100
	b._trigger_game_over()
	eq(b.high_score, 4200, "high score takes the new best")
	eq(b.is_game_over, true, "game is over")

func test_high_score_survives_a_worse_run() -> void:
	var b := board_from([[0, 1, 0]])
	b.score = 50
	b.high_score = 4200
	b._trigger_game_over()
	eq(b.high_score, 4200, "a lower score does not overwrite the best")


# =============================================================================
# Combo counting. Players reported that pops which cascade on their own were
# invisible to the combo counter; every wave a move sets off now counts.
# =============================================================================

func test_a_cascade_counts_every_wave_toward_the_combo() -> void:
	# One move, two waves: the 0-run and 2-run clear together, which drops three
	# 1s into contact. The player tapped once but caused two pops.
	var b := board_from([[1, 1, 0, 0, 0, 1, 2, 2], [2], [8]])
	b.tap_column(1)
	var e := b.tap_column(0)
	eq(count_events(e, "pop"), 2, "the move produced two pop waves")
	var combo := first_event(e, "combo")
	ok(not combo.is_empty(), "a self-cascading pop still earns a combo")
	eq(combo["count"], 2, "the combo counts both waves, not just the move")
	eq(combo["bonus"], 100, "bonus is 100 * (count - 1)")

func test_a_single_wave_move_alone_earns_no_combo() -> void:
	# One pop is not a combo — the counter has to reach two.
	var b := board_from([[9, 0, 0], [0], [9]])
	b.tap_column(1)
	var e := b.tap_column(0)
	eq(count_events(e, "pop"), 1, "one wave")
	eq(count_events(e, "combo"), 0, "and so no combo")

func test_waves_accumulate_across_consecutive_moves() -> void:
	# A two-wave cascade, then a one-wave match: 2 + 1 = 3.
	var b := board_from([[1, 1, 0, 0, 0, 1, 2, 2], [2], [9, 3, 3], [3]])
	b.tap_column(1)
	b.tap_column(0)          # two waves -> combo 2
	b.tap_column(3)
	var e := b.tap_column(2) # one more wave -> combo 3
	var combo := first_event(e, "combo")
	ok(not combo.is_empty(), "the streak continues into the next move")
	eq(combo["count"], 3, "two cascade waves plus one later wave")
	eq(combo["bonus"], 200, "bonus tracks the larger count")

func test_a_dud_move_still_resets_the_accumulated_waves() -> void:
	var b := board_from([[1, 1, 0, 0, 0, 1, 2, 2], [2], [5], [6], [9, 3, 3], [3]])
	b.tap_column(1)
	b.tap_column(0)          # two waves -> combo 2
	b.tap_column(2)
	b.tap_column(3)          # dud move -> streak back to zero
	b.tap_column(5)
	var e := b.tap_column(4) # one wave -> not enough to combo again
	eq(count_events(e, "combo"), 0, "the wave count restarts after a dud move")

func test_a_pushed_row_does_not_feed_the_combo() -> void:
	# Rows the game pushes in are not the player's doing, so waves they set off
	# must not inflate the counter.
	var b := board_from([[9, 0, 0], [0], [9]])
	b.add_row()
	var e := b.add_row()
	eq(count_events(e, "combo"), 0, "a pushed row never emits a combo")
