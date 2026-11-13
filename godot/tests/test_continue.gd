extends TestCase
## The rewarded second chance, the interstitial pacing and the string table.

func _full_column() -> Array:
	var full: Array = []
	for i in GameConfig.MAX_COLUMN_HEIGHT:
		full.append(i % 3)
	return full

func test_continue_is_only_offered_after_game_over() -> void:
	var b := board_from([[0, 1], [2], [3]])
	ok(not b.can_continue(), "a live run has nothing to continue")
	eq(b.continue_run().size(), 0, "and continuing it does nothing")
	eq(b.columns[0].size(), 2, "the board is untouched")

func test_continue_clears_the_top_of_every_column() -> void:
	var b := board_from([_full_column(), [0, 1, 0], []])
	b.score = 1234
	b.add_row()
	ok(b.is_game_over, "precondition: the run is over")
	var top_before: Array = colors_of(b, 0).slice(0, GameConfig.MAX_COLUMN_HEIGHT - GameConfig.CONTINUE_ROWS_CLEARED)

	var removed := b.continue_run()
	ok(not b.is_game_over, "the run is back in play")
	eq(b.score, 1234, "the score survives")
	eq(b.columns[0].size(), GameConfig.MAX_COLUMN_HEIGHT - GameConfig.CONTINUE_ROWS_CLEARED,
		"the tall column lost its top rows")
	eq(colors_of(b, 0), top_before, "and what is left is its bottom, in order")
	eq(b.columns[1].size(), 0, "a column shorter than the cut is emptied, not underflowed")
	eq(b.columns[2].size(), 0, "an empty column stays empty")
	eq(removed.size(), GameConfig.CONTINUE_ROWS_CLEARED + 3, "every removed box is reported")
	for cell in removed:
		ok(cell.has("col") and cell.has("row") and cell.has("color"),
			"removed cells carry what the view needs to pop them")
	ok(b._find_matches().is_empty(), "the cut cannot leave a match behind")
	eq(b.selected_column, -1, "no selection carries over")

func test_continue_works_once_per_run() -> void:
	var b := board_from([_full_column(), [0], [1]])
	b.add_row()
	b.continue_run()
	ok(b.has_used_continue, "the chance is marked spent")
	b._trigger_game_over()
	ok(not b.can_continue(), "a second game over offers no second continue")
	eq(b.continue_run().size(), 0, "and asking anyway changes nothing")
	ok(b.is_game_over, "the run stays over")

func test_a_new_run_gets_its_continue_back() -> void:
	var b := board_from([_full_column(), [0], [1]])
	b.add_row()
	b.continue_run()
	b.start()
	ok(not b.has_used_continue, "start() resets the second chance")

func test_play_carries_on_after_a_continue() -> void:
	var b := board_from([_full_column(), [0], [1]])
	b.add_row()
	b.continue_run()
	var e := b.add_row()
	eq(count_events(e, "row_add"), 1, "rows arrive again")
	ne(b.tap_column(0).size(), 0, "and taps are accepted again")

func test_interstitial_pacing() -> void:
	var n: int = GameConfig.INTERSTITIAL_EVERY_N_RUNS
	var gap: int = GameConfig.INTERSTITIAL_MIN_INTERVAL_SEC
	var now := 1_800_000_000
	ok(not Ads.should_show_interstitial(0, now, 0, false), "never before the first run")
	for played in range(1, n):
		ok(not Ads.should_show_interstitial(played, now, 0, false),
			"not after run %d" % played)
	ok(Ads.should_show_interstitial(n, now, 0, false), "on the Nth run")
	ok(Ads.should_show_interstitial(n * 3, now, now - gap, false), "and every Nth after")
	ok(not Ads.should_show_interstitial(n, now, now - gap + 1, false),
		"but not inside the minimum interval")
	ok(not Ads.should_show_interstitial(n, now, 0, true),
		"and not on a run that already watched a rewarded ad")
	ok(Ads.should_show_interstitial(n, now, now + 86400, false),
		"a clock moved backwards does not lock ads out")

func test_no_ads_without_a_backend() -> void:
	# Desktop, the editor and this suite have no SDK. Nothing may wait on one.
	ok(not Ads.available, "no backend is loaded off-device")
	ok(not Ads.is_rewarded_ready(), "so no rewarded ad is ever ready")
	ok(not Ads.has_privacy_options(), "and no consent entry point is shown")

func test_every_string_exists_in_both_languages() -> void:
	for key in L.STRINGS:
		var entry: Dictionary = L.STRINGS[key]
		for language in ["en", "tr"]:
			ok(entry.has(language) and String(entry[language]) != "",
				"'%s' has no %s text" % [key, language])
		eq(String(entry["en"]).count("%"), String(entry["tr"]).count("%"),
			"'%s' takes the same arguments in both languages" % key)

func test_language_follows_the_device() -> void:
	eq(L.resolve("tr"), "tr", "Turkish devices get Turkish")
	eq(L.resolve("TR"), "tr", "whatever the case")
	eq(L.resolve("en"), "en", "English devices get English")
	eq(L.resolve("de"), "en", "and everything else falls back to English")
	var saved := L.lang
	L.lang = "tr"
	eq(L.t("play"), "OYNA")
	L.lang = "en"
	eq(L.t("play"), "PLAY")
	L.lang = saved

func test_every_theme_has_a_translated_name() -> void:
	for theme in GameTheme.all():
		ok(L.STRINGS.has("theme_" + theme.id), "theme '%s' has a name" % theme.id)
