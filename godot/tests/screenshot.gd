extends Node
## Visual smoke test. Boots the real main scene, drives it with synthesised
## touch events, and writes PNGs so the run can actually be looked at.
##
##   godot --path godot res://tests/screenshot.tscn -- --out=/some/dir
##
## Fails the process if anything renders as a blank or single-colour frame,
## which is what a broken shader or a collapsed layout looks like.

var _out_dir := "/tmp/tripop-shots"
var _failures: Array[String] = []

## Stands in for the ad SDK so the rewarded and interstitial flows can be driven.
class _FakeAds extends RefCounted:
	signal rewarded_ready_changed()
	var rewarded_shown := 0
	var interstitials_shown := 0
	func start() -> void: pass
	func is_rewarded_ready() -> bool: return true
	func show_rewarded() -> bool:
		rewarded_shown += 1
		return true
	func is_interstitial_ready() -> bool: return true
	func show_interstitial() -> void:
		interstitials_shown += 1
	func has_privacy_options() -> bool: return false
	func show_privacy_options() -> void: pass

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		# --lang=en / --lang=tr renders the run in that language.
		if arg.begins_with("--lang="):
			L.lang = L.resolve(arg.substr(7))
		# --size=1290x2796 renders at an exact pixel size, for store screenshots.
		# Borderless, because macOS clamps a titled window to the screen.
		if arg.begins_with("--size="):
			var parts := arg.substr(7).split("x")
			if parts.size() == 2:
				var window := get_window()
				window.borderless = true
				window.size = Vector2i(int(parts[0]), int(parts[1]))
				window.position = Vector2i.ZERO
		# --insets=59,34 gives the game a phone's top and bottom safe area.
		if arg.begins_with("--insets="):
			var insets := arg.substr(9).split(",")
			if insets.size() == 2:
				load("res://scripts/view/game.gd").safe_area_override = Vector2(float(insets[0]), float(insets[1]))
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run()

func _run() -> void:
	# The root is still building its children during _ready; wait a frame first.
	await get_tree().process_frame
	# Always start from the shipped defaults, whatever a previous run persisted.
	Theming.set_theme(GameTheme.DEFAULT_ID)
	Storage.set_colorblind_shapes(false)
	Storage.remember_mode(GameConfig.COLUMN_COUNT, GameConfig.COLOR_COUNT)
	# This run rewrites progress the pacing depends on; put it back afterwards.
	var saved_games: int = Storage.games_played
	var saved_last_ad: int = Storage.last_interstitial_at
	var saved_ftue: bool = Storage.ftue_completed
	Storage.ftue_completed = false

	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _settle(24)
	await _shoot("01-menu")

	# The mode pickers must default to 4x4 and actually take a choice.
	if _find_button(main, "4") == null or _find_button(main, "5") == null:
		_failures.append("the column/colour pickers are missing from the menu")
	if Storage.last_column_count != 4 or Storage.last_color_count != 4:
		_failures.append("the default mode is not 4x4 (got %dx%d)"
			% [Storage.last_column_count, Storage.last_color_count])

	# Every theme has to render the menu without collapsing or going blank.
	for theme in GameTheme.all():
		Theming.set_theme(theme.id)
		await _settle(18)
		await _shoot("01-menu-%s" % theme.id)
	Theming.set_theme(GameTheme.DEFAULT_ID)
	await _settle(12)

	# The settings sheet carries the theme picker.
	var menu := _find_menu(main)
	if menu == null:
		_failures.append("the menu screen never appeared")
	else:
		menu._open_settings()
		await _settle(24)
		await _shoot("01b-settings")
		for node in menu.get_children():
			if node.get_script() != null and node.has_method("_dismiss"):
				node._dismiss()
		await _settle(16)

		# Both pickers must take a choice. Buttons are ordered SÜTUN then RENK.
		var threes := _find_buttons(main, "3")
		var fives := _find_buttons(main, "5")
		var fours := _find_buttons(main, "4")
		if threes.size() < 2 or fives.size() < 2 or fours.size() < 2:
			_failures.append("expected two 3/4/5 pickers, found %d/%d/%d"
				% [threes.size(), fours.size(), fives.size()])
		else:
			fives[1].emit_signal("pressed")   # RENK -> 5
			await _settle(12)
			if menu._colors_choice != 5:
				_failures.append("the colour picker did not register 5")
			if _showcase_count(menu) != 5:
				_failures.append("the preview shows %d boxes for 5 colours"
					% _showcase_count(menu))
			await _shoot("01c-picker-5-colors")

			threes[0].emit_signal("pressed")  # SÜTUN -> 3
			await _settle(10)
			if menu._columns_choice != 3:
				_failures.append("the column picker did not register 3")

			# Back to the shipped default for the rest of the run.
			fours[0].emit_signal("pressed")
			fours[1].emit_signal("pressed")
			await _settle(10)

	if not _press_button_with_text(main, L.t("play")):
		_failures.append("could not find the play button on the menu")
	await _settle(26)
	if Storage.last_column_count != 4 or Storage.last_color_count != 4:
		_failures.append("playing did not persist the chosen mode (got %dx%d)"
			% [Storage.last_column_count, Storage.last_color_count])
	await _shoot("02-game-start")
	# The first-run hint fades in a moment after the board appears.
	await get_tree().create_timer(0.9).timeout
	await _shoot("02b-first-run-hint")

	# Play a while: tap columns to select and move boxes around.
	var game := _find_game(main)
	if game == null:
		_failures.append("the game screen never appeared")
	else:
		# Prove touch reaches the board before relying on it for anything else.
		# Without this the tap loop below silently does nothing and every later
		# assertion passes trivially — which is exactly what happened once.
		_tap_column(game, 0)
		await _settle(10)
		if game.board.selected_column != 0:
			_failures.append("a touch on column 0 did not select it — input is not reaching the board")
		_tap_column(game, 0)
		await _settle(10)
		if game.board.selected_column != -1:
			_failures.append("tapping the selected column again did not deselect it")

		var layout_before: String = game.board.to_debug_string()
		for i in 26:
			_tap_column(game, i % game.column_count)
			await _settle(6)
			_check_view_matches_board(game, "after tap %d" % i)
		# Compare the layout, not the box count: moves alone never change the
		# count, and on a fast display no row lands inside this window.
		if game.board.to_debug_string() == layout_before and game.board.score == 0:
			_failures.append("26 taps changed nothing on the board")
		await _shoot("03-game-played")

		# The pause modal, over a live board.
		game.pause_game()
		await _settle(20)
		await _shoot("03b-paused")
		for node in game._overlays.get_children():
			if node.has_signal("resume_pressed"):
				node.emit_signal("resume_pressed")
		await _settle(12)

		# Let the time bar push several rows in so the stacks build up.
		for _i in 6:
			game._run_timeline(game.board.add_row())
			await _settle(14)
			_check_view_matches_board(game, "after a pushed row")
		await _shoot("04-rows-added")

		# Colourblind shapes, which nothing else in the run turns on. Toggling it
		# mid-game must rebuild the boxes without desyncing them from the board.
		Storage.set_colorblind_shapes(true)
		await _settle(16)
		_check_view_matches_board(game, "after enabling colourblind shapes")
		await _shoot("04b-colorblind")
		Storage.set_colorblind_shapes(false)
		await _settle(12)
		_check_view_matches_board(game, "after disabling colourblind shapes")

		# Switching theme mid-run must restyle without losing the run. Hold the
		# time bar first: this checks that a restyle leaves the board alone, and
		# a row landing mid-sweep would otherwise look like the restyle did it.
		for theme in GameTheme.all():
			game._frozen_remaining = 999.0
			var score_at_switch: int = game.board.score
			var boxes_at_switch: int = _total_boxes(game)
			Theming.set_theme(theme.id)
			await _settle(18)
			_check_view_matches_board(game, "after switching to theme %s" % theme.id)
			if game.board.score != score_at_switch or _total_boxes(game) != boxes_at_switch:
				_failures.append("switching to theme %s disturbed the run" % theme.id)
			await _shoot("05-theme-%s" % theme.id)
		Theming.set_theme(GameTheme.DEFAULT_ID)
		await _settle(12)
		_check_view_matches_board(game, "after returning to the default theme")
		game._frozen_remaining = 0.0
		game._time_bar.set_frozen(false)

		# Exercise the feedback paths that ordinary play rarely reaches in a
		# short run: the combo banner and the frozen time bar.
		await _apply_and_shoot(game, {"t": Board.E_COMBO, "count": 3, "bonus": 200},
			"05-combo")
		await _apply_and_shoot(game,
			{"t": Board.E_FREEZE, "duration": GameConfig.TIME_FREEZER_DURATION},
			"06-time-frozen")
		game._frozen_remaining = 0.0
		game._time_bar.set_frozen(false)

		# Drive to game over and capture the overlay. Pushing a row while the
		# previous timeline is still playing queues it, so after the board is
		# over there is still a backlog to drain before the overlay appears.
		var fake := _FakeAds.new()
		Ads.set_backend(fake)
		await _drive_to_game_over(game)
		await _shoot("07-game-over")

		# The rewarded second chance: offered once, clears the top of the board,
		# and hands back a run that plays.
		var first := _find_overlay(game, "replay_pressed")
		if first == null or first._continue == null:
			_failures.append("game over did not offer the rewarded continue")
		else:
			var score_before: int = game.board.score
			var tallest_before := 0
			for c in game.board.columns:
				tallest_before = maxi(tallest_before, c.size())
			first._on_continue_pressed()
			await _wait_until(func() -> bool: return not game._finished, 300)
			await _settle(30)
			if fake.rewarded_shown != 1:
				_failures.append("continue showed %d rewarded ads, expected 1" % fake.rewarded_shown)
			if game.board.is_game_over or game._finished:
				_failures.append("continue did not put the run back in play")
			if game.board.score != score_before:
				_failures.append("continue changed the score")
			if game._overlays.get_child_count() > 0:
				_failures.append("continue left the game-over panel on screen")
			var tallest_after := 0
			for c in game.board.columns:
				tallest_after = maxi(tallest_after, c.size())
			if tallest_after > tallest_before - GameConfig.CONTINUE_ROWS_CLEARED:
				_failures.append("continue did not clear the top of the board (%d -> %d)"
					% [tallest_before, tallest_after])
			_check_view_matches_board(game, "after continue")
			await _shoot("07b-continued")

			Storage.games_played = GameConfig.INTERSTITIAL_EVERY_N_RUNS
			Storage.last_interstitial_at = 0
			await _drive_to_game_over(game)
			var second := _find_overlay(game, "replay_pressed")
			if second != null and second._continue != null:
				_failures.append("a second game over offered the continue again")
			if Storage.games_played != GameConfig.INTERSTITIAL_EVERY_N_RUNS:
				_failures.append("a continued run was counted as two runs")
			await _shoot("07c-game-over-after-continue")

		# Replay must return a clean, playable board rather than a half-torn-down
		# one. This is the path a player hits every single run.
		var overlay := _find_overlay(game, "replay_pressed")
		if overlay != null:
			overlay.emit_signal("replay_pressed")
			await _settle(30)
			if game.board.is_game_over:
				_failures.append("replay left the board in a game-over state")
			if game._overlays.get_child_count() > 0:
				_failures.append("replay left %d overlay(s) on screen"
					% game._overlays.get_child_count())
			if game.board.score != 0:
				_failures.append("replay kept the old score (%d)" % game.board.score)
			_check_view_matches_board(game, "after replay")
			for c in game._columns.size():
				if game._columns[c].boxes.size() != GameConfig.INITIAL_ROWS:
					_failures.append("after replay column %d has %d boxes, expected %d"
						% [c, game._columns[c].boxes.size(), GameConfig.INITIAL_ROWS])
			# And it must still respond to input.
			_tap_column(game, 0)
			await _settle(12)
			if game.board.selected_column != 0:
				_failures.append("the board stopped responding to taps after replay")
			await _shoot("08-after-replay")
			if fake.interstitials_shown != 0:
				_failures.append("an interstitial followed a run that watched a rewarded ad")

			# And the paced interstitial: due on this run, shown once on replay.
			Storage.games_played = GameConfig.INTERSTITIAL_EVERY_N_RUNS - 1
			Storage.last_interstitial_at = 0
			await _drive_to_game_over(game)
			var third := _find_overlay(game, "replay_pressed")
			if third != null:
				third.emit_signal("replay_pressed")
				await _settle(30)
				if fake.interstitials_shown != 1:
					_failures.append("the due interstitial was shown %d times, expected 1"
						% fake.interstitials_shown)
				if game.board.is_game_over or game._overlays.get_child_count() > 0:
					_failures.append("replay after an interstitial did not start a clean run")
				_check_view_matches_board(game, "after interstitial replay")

		Ads.set_backend(null)

	Storage.games_played = saved_games
	Storage.last_interstitial_at = saved_last_ad
	Storage.ftue_completed = saved_ftue
	Storage.save_now()

	if _failures.is_empty():
		print("SCREENSHOTS OK -> %s" % _out_dir)
		get_tree().quit(0)
	else:
		for f in _failures:
			print("SCREENSHOT FAILURE: %s" % f)
		get_tree().quit(1)

## Pushes rows until the run ends, then waits for the game-over panel. Pushing a
## row while the previous timeline is still playing queues it, so once the board
## is over there is still a backlog to drain before the overlay appears.
func _drive_to_game_over(game: Node) -> void:
	var guard := 0
	while not game.board.is_game_over and guard < 60:
		guard += 1
		game._run_timeline(game.board.add_row())
		await _settle(3)
	if not game.board.is_game_over:
		_failures.append("could not drive the board to game over")
	if not await _wait_until(func() -> bool:
			return _find_overlay(game, "replay_pressed") != null, 900):
		_failures.append("the game-over overlay never appeared")
	await _settle(24)

## Feeds one event straight into the view, for states a short run rarely reaches.
func _apply_and_shoot(game: Node, event: Dictionary, name: String) -> void:
	await game._apply(event)
	await _settle(16)
	await _shoot(name)

## Polls `condition` for up to `max_frames`. Returns whether it came true.
func _wait_until(condition: Callable, max_frames: int) -> bool:
	for _i in max_frames:
		if condition.call():
			return true
		await get_tree().process_frame
	return false

func _total_boxes(game: Node) -> int:
	var n := 0
	for c in game.board.columns:
		n += c.size()
	return n

func _find_overlay(game: Node, signal_name: String) -> Node:
	for node in game._overlays.get_children():
		if node.has_signal(signal_name):
			return node
	return null

func _settle(frames: int) -> void:
	for _i in frames:
		await get_tree().process_frame

func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_tree().root.get_texture().get_image()
	var path := "%s/%s.png" % [_out_dir, name]
	image.save_png(path)
	_check_not_blank(image, name)
	print("  wrote %s  (%dx%d)" % [path, image.get_width(), image.get_height()])

## The single most valuable check here: the on-screen stack must agree with the
## board, box for box. A desync is how a match-3 ends up unresponsive — the
## player taps what they see, and the logic acts on something else.
func _check_view_matches_board(game: Node, when: String) -> void:
	if game._playing:
		return  # mid-timeline, the view is deliberately behind
	var board = game.board
	for c in game._columns.size():
		var view_boxes: Array = game._columns[c].boxes
		var model: Array = board.columns[c]
		if view_boxes.size() != model.size():
			_failures.append("%s: column %d shows %d boxes but the board has %d"
				% [when, c, view_boxes.size(), model.size()])
			return
		for r in model.size():
			if view_boxes[r].data.uid != model[r].uid:
				_failures.append("%s: column %d row %d shows box %d, board has %d"
					% [when, c, r, view_boxes[r].data.uid, model[r].uid])
				return

## A frame that is one flat colour means nothing drew.
func _check_not_blank(image: Image, name: String) -> void:
	var seen := {}
	var w := image.get_width()
	var h := image.get_height()
	for y in range(0, h, maxi(h / 60, 1)):
		for x in range(0, w, maxi(w / 60, 1)):
			seen[image.get_pixel(x, y).to_rgba32()] = true
	if seen.size() < 6:
		_failures.append("%s rendered only %d distinct colours — nothing drew"
			% [name, seen.size()])

func _find_game(node: Node) -> Node:
	for child in node.get_children():
		if child.get_script() != null and child.has_method("_run_timeline"):
			return child
	return null

func _press_button_with_text(root: Node, text: String) -> bool:
	var button := _find_button(root, text)
	if button == null:
		return false
	button.emit_signal("pressed")
	return true

func _find_menu(root: Node) -> Node:
	for child in root.get_children():
		if child.get_script() != null and child.has_signal("play_pressed"):
			return child
	return null

func _showcase_count(menu: Node) -> int:
	var host: Node2D = menu._showcase.get_node_or_null("Host")
	if host == null:
		return -1
	var n := 0
	for child in host.get_children():
		if child is BoxNode and not child.is_queued_for_deletion():
			n += 1
	return n

func _find_buttons(node: Node, text: String, out: Array = []) -> Array:
	if node is Button and (node as Button).text == text:
		out.append(node)
	for child in node.get_children():
		_find_buttons(child, text, out)
	return out

func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null

## Synthesises a real touch on the middle of a column, through Godot's input
## pipeline — so this exercises the same code path a finger does.
func _tap_column(game: Node, index: int) -> void:
	var column = game._columns[index]
	var local: Vector2 = column.position + column.column_size * 0.5
	var point: Vector2 = game._board_layer.get_global_transform() * local

	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = point
	press.index = 0
	Input.parse_input_event(press)

	var release := InputEventScreenTouch.new()
	release.pressed = false
	release.position = point
	release.index = 0
	Input.parse_input_event(release)
