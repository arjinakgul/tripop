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

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run()

func _run() -> void:
	# The root is still building its children during _ready; wait a frame first.
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _settle(45)
	await _shoot("01-menu")

	# Pick 4 columns / 4 colours so the shot exercises more than the defaults.
	_press_button_with_text(main, "4")
	await _settle(12)

	if not _press_button_with_text(main, "OYNA"):
		_failures.append("could not find the OYNA button on the menu")
	await _settle(50)
	await _shoot("02-game-start")

	# Play a while: tap columns to select and move boxes around.
	var game := _find_game(main)
	if game == null:
		_failures.append("the game screen never appeared")
	else:
		for i in 26:
			_tap_column(game, i % game.column_count)
			await _settle(9)
			_check_view_matches_board(game, "after tap %d" % i)
		await _shoot("03-game-played")

		# The pause modal, over a live board.
		game.pause_game()
		await _settle(40)
		await _shoot("03b-paused")
		for node in game._overlays.get_children():
			if node.has_signal("resume_pressed"):
				node.emit_signal("resume_pressed")
		await _settle(20)

		# Let the time bar push several rows in so the stacks build up.
		for _i in 6:
			game._run_timeline(game.board.add_row())
			await _settle(26)
			_check_view_matches_board(game, "after a pushed row")
		await _shoot("04-rows-added")

		# Drive to game over and capture the overlay.
		var guard := 0
		while not game.board.is_game_over and guard < 90:
			guard += 1
			game._run_timeline(game.board.add_row())
			await _settle(14)
		await _settle(70)
		await _shoot("05-game-over")

	if _failures.is_empty():
		print("SCREENSHOTS OK -> %s" % _out_dir)
		get_tree().quit(0)
	else:
		for f in _failures:
			print("SCREENSHOT FAILURE: %s" % f)
		get_tree().quit(1)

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
