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

func test_row_bomb_clears_across_every_column() -> void:
	var b := board_from(
		[[5, 0, 0], [0], [7, 8, 9]],
		[[NONE, ROW_BOMB, NONE], [NONE], []]
	)
	b.tap_column(1)
	b.tap_column(0)
	# The run occupied rows 1-2; after it clears, column 0 holds only the 5.
	# The bomb fires at row 1, clamped per column to whatever height remains.
	eq(colors_of(b, 0), [], "column 0's last box was at the clamped row")
	eq(colors_of(b, 2).size(), 2, "one box removed from column 2")
	eq(colors_of(b, 2), [7, 9], "and it was the row-1 box")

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
