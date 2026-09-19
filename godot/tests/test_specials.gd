extends TestCase
## Special boxes: bombs, freezer, row remover, row adder, and their chains.

const NONE := GameConfig.SpecialType.NONE
const COLUMN_BOMB := GameConfig.SpecialType.COLUMN_BOMB
const ROW_BOMB := GameConfig.SpecialType.ROW_BOMB
const FREEZER := GameConfig.SpecialType.TIME_FREEZER
const ROW_REMOVER := GameConfig.SpecialType.ROW_REMOVER
const ROW_ADDER := GameConfig.SpecialType.ROW_ADDER

## Board where matching column 0 detonates one special sitting in the run.
static func board_with_special(kind: int, col2: Array = [7, 8, 9]) -> Board:
	return board_from(
		[[5, 0, 0], [0], col2],
		[[NONE, kind, NONE], [NONE], []]
	)

func test_column_bomb_clears_its_whole_column() -> void:
	var b := board_from(
		[[5, 6, 0, 0], [0], [7, 8]],
		[[NONE, NONE, COLUMN_BOMB, NONE], [NONE], []]
	)
	var e := b.tap_column(1)
	e = b.tap_column(0)
	eq(colors_of(b, 0), [], "the bomb took the survivors with it")
	eq(colors_of(b, 2), [7, 8], "other columns are untouched")
	eq(count_events(e, "special_pop"), 1, "one special blast")

func test_row_bomb_clears_the_level_it_sits_on() -> void:
	var b := board_from(
		[[5, 0, 0], [0], [7, 8, 9]],
		[[NONE, ROW_BOMB, NONE], [NONE], []]
	)
	b.tap_column(1)
	b.tap_column(0)
	# The bomb sat at level 1. After its own run clears, column 0 is one box tall
	# and so has nothing at level 1 — it keeps its floor box.
	eq(colors_of(b, 0), [5], "column 0 has nothing standing at that level")
	eq(colors_of(b, 2), [7, 9], "column 2 loses exactly its level-1 box")

func test_row_bomb_spares_columns_too_short_to_reach_the_level() -> void:
	# The regression this replaced: the row index was clamped into each column's
	# range, so a short column lost its top box as if the blast bent to find it.
	var b := board_from(
		[[9, 9, 0, 0], [0], [1], [2, 3, 4, 5, 6]],
		[[NONE, NONE, ROW_BOMB, NONE], [NONE], [], []]
	)
	b.tap_column(1)
	b.tap_column(0)
	# The bomb detonates at level 2.
	eq(colors_of(b, 1), [], "the emptied column stays empty")
	eq(colors_of(b, 2), [1], "a one-box column is untouched, not decapitated")
	eq(colors_of(b, 3), [2, 3, 5, 6], "a tall column loses only its level-2 box")

func test_row_bomb_on_the_floor_clears_every_column_base() -> void:
	var b := board_from(
		[[0, 0, 0], [7, 8], [9]],
		[[ROW_BOMB, NONE, NONE], [], []]
	)
	# Resolve the staged match directly so the bomb fires from level 0.
	b._is_player_move = true
	b._resolve_matches()
	eq(colors_of(b, 1), [8], "column 1 loses its floor box")
	eq(colors_of(b, 2), [], "a one-box column loses that box, which is at level 0")

func test_time_freezer_emits_a_freeze() -> void:
	var b := board_with_special(FREEZER)
	b.tap_column(1)
	var e := b.tap_column(0)
	var f := first_event(e, "freeze")
	ok(not f.is_empty(), "a freeze event fires")
	near(f["duration"], GameConfig.TIME_FREEZER_DURATION, 0.001, "freeze lasts 3s")
	eq(count_events(e, "special_pop"), 0, "the freezer removes nothing")

func test_row_remover_takes_the_bottom_row_everywhere() -> void:
	var b := board_from(
		[[5, 0, 0], [0], [7, 8, 9]],
		[[NONE, ROW_REMOVER, NONE], [NONE], []]
	)
	b.tap_column(1)
	b.tap_column(0)
	eq(colors_of(b, 0), [], "column 0 had one box left and it was the bottom one")
	eq(colors_of(b, 2), [8, 9], "column 2 lost its floor box")

func test_row_adder_defers_a_punishing_row() -> void:
	var b := board_with_special(ROW_ADDER)
	b.tap_column(1)
	var e := b.tap_column(0)
	eq(count_events(e, "row_add"), 0, "the row is not pushed in mid-cascade")
	ok(b.consume_pending_row_add(), "it is queued for after the animation settles")
	ok(not b.consume_pending_row_add(), "and only fires once")

func test_specials_score_200_except_the_row_adder() -> void:
	var freezer := board_with_special(FREEZER)
	freezer.tap_column(1)
	freezer.tap_column(0)
	eq(freezer.score, GameConfig.BASE_MATCH_SCORE + GameConfig.SPECIAL_EFFECT_SCORE,
		"match 100 + special 200")

	var adder := board_with_special(ROW_ADDER)
	adder.tap_column(1)
	adder.tap_column(0)
	eq(adder.score, GameConfig.BASE_MATCH_SCORE, "the row adder is a penalty, not a reward")

func test_special_blast_chains_into_another_special() -> void:
	# Matching column 0 fires a column bomb; the bomb's blast catches a freezer
	# further up the same column, which must then fire too.
	var b := board_from(
		[[5, FREEZER, 0, 0], [0], [7]],
		[[NONE, FREEZER, COLUMN_BOMB, NONE], [NONE], []]
	)
	var e := b.tap_column(1)
	e = b.tap_column(0)
	ok(not first_event(e, "freeze").is_empty(), "the caught freezer detonated as well")
	eq(colors_of(b, 0), [], "column 0 is gone")

func test_special_roll_respects_the_grace_period() -> void:
	var b := Board.new(3, 3, 3)
	b.start()
	b.total_rows_added = 0
	for _i in 200:
		eq(b._roll_special(), NONE, "no specials before 3 rows have been pushed in")

func test_special_roll_produces_every_kind_eventually() -> void:
	var b := Board.new(3, 3, 11)
	b.start()
	b.total_rows_added = 50
	var seen := {}
	for _i in 20000:
		seen[b._roll_special()] = true
	for kind in [COLUMN_BOMB, ROW_BOMB, FREEZER, ROW_REMOVER, ROW_ADDER]:
		ok(seen.has(kind), "kind %d can spawn" % kind)
	ok(seen.has(NONE), "most rolls produce a plain box")

func test_special_spawn_rate_is_about_12_percent() -> void:
	var b := Board.new(3, 3, 23)
	b.start()
	b.total_rows_added = 50
	var specials := 0
	var trials := 40000
	for _i in trials:
		if b._roll_special() != NONE:
			specials += 1
	var rate := float(specials) / float(trials)
	ok(absf(rate - GameConfig.SPECIAL_SPAWN_CHANCE) < 0.01,
		"observed spawn rate %.4f should be near 0.12" % rate)

func test_row_bomb_does_not_hit_a_box_that_fell_into_its_level() -> void:
	# The blast resolves after its own match has cleared, so the bomb's column
	# has already collapsed. Targeting by level index would hit whichever box
	# dropped into that slot — a box that was never on the bomb's row, popping
	# somewhere visibly higher up.
	#
	# Column 0 holds two runs that clear together: the 0s at levels 1-3 (the bomb
	# among them) and the 8s at levels 5-7. That leaves the 9 and the 7, and the
	# 7 settles into level 1 where the bomb used to be. It was never on the
	# bomb's row, so it has to survive.
	var b := board_from(
		[[9, 0, 0, 0, 7, 8, 8], [8], [1, 2, 3, 4, 5]],
		[[NONE, ROW_BOMB, NONE, NONE, NONE, NONE, NONE], [NONE], []]
	)
	b.tap_column(1)
	b.tap_column(0)
	eq(colors_of(b, 0), [9, 7], "the box that fell into the vacated level survives")
	eq(colors_of(b, 2), [1, 3, 4, 5], "the real level-1 box in another column goes")
