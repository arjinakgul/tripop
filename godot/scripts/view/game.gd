extends Control
## The game screen. Owns a Board, and replays the event lists it returns as a
## tween timeline.
##
## The view never reads live board state while replaying — by the time an event
## list arrives the board has already resolved the whole cascade — so every
## event carries what the view needs to reproduce that step.

signal exit_to_menu()
signal run_finished(score: int)

const SIDE_PADDING := 6.0
const BOTTOM_PADDING := 14.0
const TIME_BAR_GAP := 10.0
const MIN_SAFE_TOP := 12.0

## If a timeline somehow fails to finish, resynchronise rather than sit frozen.
## Nothing should ever trip this; it exists so that a bug can never present to a
## player as the unrecoverable freeze the Flutter build was reported to hit.
const TIMELINE_WATCHDOG := 8.0

var board: Board
var column_count := GameConfig.COLUMN_COUNT
var color_count := GameConfig.COLOR_COUNT

var _columns: Array[ColumnNode] = []
var _board_layer: Node2D
var _fx: Fx
var _time_bar: TimeBar
var _score_display: ScoreDisplay
var _combo: ComboDisplay
var _overlays: CanvasLayer

var _playing := false
var _play_started := 0.0
var _pending_events: Array = []
var _queued_tap := -1
var _paused := false
var _finished := false

var _bar_elapsed := 0.0
var _holding := false
var _frozen_remaining := 0.0
var _warned_columns := {}
var _last_score_delta := 0
var _needs_resync := false

var _hint: Control = null
var _hint_step := 0

var _pause_button: Button
var _background: ColorRect
var _bg_material: ShaderMaterial
var _board_origin := Vector2.ZERO
var _layout_size := Vector2.ZERO

# =============================================================================
# Setup
# =============================================================================

func configure(p_columns: int, p_colors: int) -> void:
	column_count = p_columns
	color_count = p_colors

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	mouse_filter = Control.MOUSE_FILTER_STOP

	var background := ColorRect.new()
	var bg_material := ShaderMaterial.new()
	bg_material.shader = load("res://shaders/background.gdshader")
	_background = background
	_bg_material = bg_material
	background.material = bg_material
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	_board_layer = Node2D.new()
	add_child(_board_layer)

	_fx = Fx.new()
	_fx.z_index = 50
	_board_layer.add_child(_fx)

	_time_bar = TimeBar.new()
	add_child(_time_bar)

	_score_display = ScoreDisplay.new()
	add_child(_score_display)

	_combo = ComboDisplay.new()
	_combo.z_index = 100
	add_child(_combo)

	_pause_button = UiKit.icon_button("pause")
	_pause_button.pressed.connect(pause_game)
	add_child(_pause_button)

	_overlays = CanvasLayer.new()
	_overlays.layer = 10
	add_child(_overlays)

	board = Board.new(column_count, color_count)
	board.high_score = Storage.high_score

	_build_layout()
	_start_run()

	get_viewport().size_changed.connect(_on_viewport_resized)
	Storage.display_settings_changed.connect(_on_display_settings_changed)
	Theming.changed.connect(apply_theme)

## Restyles a run in progress. The theme can be changed from the pause menu, and
## rebuilding the screen there would throw the run away — so everything that
## carries a colour is updated in place and the boxes are rebuilt from the board.
func apply_theme() -> void:
	if _bg_material != null:
		Theming.style_background(_bg_material, 0.6,
			get_viewport_rect().size.x / maxf(get_viewport_rect().size.y, 1.0))
	for column in _columns:
		column.apply_theme()
	if _time_bar != null:
		_time_bar.queue_redraw()
	_restyle_hud()
	_on_display_settings_changed()

## The score labels and pause glyph bake their colours in, so they are rebuilt.
func _restyle_hud() -> void:
	if _score_display != null:
		var best := _score_display.high_score
		_score_display.queue_free()
		_score_display = ScoreDisplay.new()
		add_child(_score_display)
		_score_display.high_score = best
		_score_display.reset(board.score if board != null else 0)
	if _pause_button != null:
		_pause_button.queue_free()
		_pause_button = UiKit.icon_button("pause")
		_pause_button.pressed.connect(pause_game)
		add_child(_pause_button)
	_build_layout_positions()

## Boxes are built once, so a display setting change means rebuilding them.
## Deferred if a timeline is mid-flight: resyncing then would throw away the
## animation the player is watching.
func _on_display_settings_changed() -> void:
	if _playing:
		_needs_resync = true
		return
	_resync()

func _on_viewport_resized() -> void:
	# Rebuild geometry, then rebuild the boxes at their new size.
	_build_layout()
	_resync()

## Top and bottom insets in viewport units, for rendering store screenshots on a
## desktop, where the display's safe area says nothing about a phone. Negative
## (the default) means "ask the display".
static var safe_area_override := Vector2(-1.0, -1.0)

## The home-indicator inset on modern iPhones is about 34pt. The ported constant
## was a flat 20, which would have put the time bar underneath it.
func _safe_area_bottom() -> float:
	if safe_area_override.y >= 0.0:
		return safe_area_override.y
	var window := DisplayServer.window_get_size()
	if window.y <= 0:
		return 0.0
	var safe := DisplayServer.get_display_safe_area()
	var scale_y: float = get_viewport_rect().size.y / float(window.y)
	var inset: float = float(window.y - (safe.position.y + safe.size.y)) * scale_y
	return maxf(inset, 0.0)

func _safe_area_top() -> float:
	if safe_area_override.x >= 0.0:
		return maxf(safe_area_override.x, MIN_SAFE_TOP)
	var window := DisplayServer.window_get_size()
	if window.y <= 0:
		return MIN_SAFE_TOP
	var safe := DisplayServer.get_display_safe_area()
	var scale_y: float = get_viewport_rect().size.y / float(window.y)
	return maxf(float(safe.position.y) * scale_y, MIN_SAFE_TOP)

## Ported verbatim from TripopGame.onLoad so the proportions testers know survive.
func _geometry() -> Dictionary:
	var view := get_viewport_rect().size
	var top_padding := _safe_area_top() + 10.0
	var time_bar_y := view.y - BOTTOM_PADDING - _safe_area_bottom() - TimeBar.HEIGHT
	var play_area := time_bar_y - top_padding - TIME_BAR_GAP
	var header_height := play_area / float(GameConfig.MAX_COLUMN_HEIGHT + 1)
	var column_height := play_area - header_height
	return {
		"view": view,
		"top_padding": top_padding,
		"time_bar_y": time_bar_y,
		"columns_top": top_padding + header_height,
		"column_height": column_height,
		"box_height": column_height / float(GameConfig.MAX_COLUMN_HEIGHT) - BoxNode.GAP,
		"column_width": (view.x - SIDE_PADDING * 2.0
			- ColumnNode.SPACING * float(column_count - 1)) / float(column_count),
	}

func _build_layout() -> void:
	_build_layout_positions()
	_rebuild_columns()

## Positions the HUD. Safe to call on its own after the HUD nodes are replaced.
func _build_layout_positions() -> void:
	var g := _geometry()
	var view: Vector2 = g["view"]
	_layout_size = view

	_pause_button.position = Vector2(view.x - 56.0, g["top_padding"] + 2.0)

	_score_display.position = Vector2(20.0, g["top_padding"])
	# Reserve the pause button's corner: a five-figure best used to run into it.
	_score_display.size = Vector2(view.x - 128.0, 34.0)
	_score_display.high_score = board.high_score if board != null else Storage.high_score

	_time_bar.position = Vector2(0.0, g["time_bar_y"])
	_time_bar.setup(view.x)

	_combo.position = Vector2(view.x * 0.5,
		g["columns_top"] + g["column_height"] * 0.3)

	_board_origin = Vector2.ZERO
	_board_layer.position = _board_origin

func _rebuild_columns() -> void:
	var g := _geometry()
	for column in _columns:
		column.queue_free()
	_columns.clear()

	for i in column_count:
		var column := ColumnNode.new()
		_board_layer.add_child(column)
		column.position = Vector2(
			SIDE_PADDING + float(i) * (float(g["column_width"]) + ColumnNode.SPACING),
			g["columns_top"])
		column.setup(i, g["column_width"], g["column_height"], g["box_height"])
		_columns.append(column)

func _start_run() -> void:
	board.start()
	_resync()
	_score_display.reset(0)
	_score_display.high_score = board.high_score
	_bar_elapsed = 0.0
	_time_bar.progress = 0.0
	_time_bar.set_frozen(false)
	_frozen_remaining = 0.0
	_playing = false
	_pending_events.clear()
	_queued_tap = -1
	_paused = false
	_finished = false
	_holding = false
	_combo.hide_now()
	_show_first_run_hint()

## Rebuilds every box node from the board. Used on start, resize, restart and by
## the watchdog — it is always safe to call.
func _resync() -> void:
	for c in _columns.size():
		_columns[c].clear_boxes()
		if c >= board.columns.size():
			continue
		for r in board.columns[c].size():
			_columns[c].add_box(board.columns[c][r])
		_columns[c].set_selected(board.selected_column == c)
		_columns[c].set_warning(board.is_column_warning(c))
	_fx.clear()

# =============================================================================
# Input
# =============================================================================

## Touch is handled here rather than in _unhandled_input.
##
## This node is a full-screen Control, and a Control with the default
## MOUSE_FILTER_STOP consumes pointer events during the GUI pass — so
## _unhandled_input is never reached and the game does not respond to touch at
## all. The pause button is a child Control and still takes its own taps first.
func _gui_input(event: InputEvent) -> void:
	if _paused or _finished:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var index := _column_at(touch.position)
			if index >= 0:
				_holding = true
				_on_column_tapped(index)
				accept_event()
		else:
			_holding = false
			accept_event()

func _column_at(viewport_point: Vector2) -> int:
	var local: Vector2 = _board_layer.get_global_transform().affine_inverse() * viewport_point
	for column in _columns:
		if Rect2(column.position, column.column_size).has_point(local):
			return column.column_index
	return -1

func _on_column_tapped(index: int) -> void:
	if board.is_game_over:
		return
	if _playing:
		# Queue it rather than dropping it — a tap during a cascade still counts.
		_queued_tap = index
		return
	_run_timeline(board.tap_column(index))

# =============================================================================
# Timeline playback
# =============================================================================

## Plays `events`, and anything that arrives while it is still playing.
##
## Events are appended to a queue rather than dropped when a timeline is already
## running. The board mutates the instant its method is called, so discarding an
## event list would leave the view showing a board that no longer exists — a
## desync the player experiences as taps landing on the wrong box. The visual
## test asserts view/board agreement after every step and caught exactly that.
func _run_timeline(events: Array) -> void:
	if events.is_empty():
		return
	_pending_events.append_array(events)
	if _playing:
		return

	_playing = true
	_play_started = _now()

	var guard := 0
	while guard < 512:
		guard += 1
		if _pending_events.is_empty():
			# A Row Adder that fired mid-cascade lands once the board has settled.
			if board.consume_pending_row_add() and not board.is_game_over:
				_pending_events.append_array(board.add_row())
			if _pending_events.is_empty():
				break
		await _apply(_pending_events.pop_front())

	_refresh_column_states()
	_playing = false
	if _needs_resync:
		_needs_resync = false
		_resync()
	_drain_queued_tap()

func _drain_queued_tap() -> void:
	if _queued_tap < 0:
		return
	var index := _queued_tap
	_queued_tap = -1
	if board.is_game_over or _paused or _finished:
		return
	_run_timeline(board.tap_column(index))

func _apply(event: Dictionary) -> void:
	match event["t"]:
		Board.E_SELECT:
			var column := _columns[event["col"]]
			column.set_selected(true)
			var box := column.top_box()
			if box != null:
				box.animate_select()
			Sfx.play("tap")
			Juice.light_tap()

		Board.E_DESELECT:
			var column := _columns[event["col"]]
			column.set_selected(false)
			var box := column.top_box()
			if box != null:
				box.animate_deselect(column.slot_position(column.boxes.size() - 1).y)
			Sfx.play("deselect")

		Board.E_BLOCKED:
			_columns[event["col"]].shake()
			Sfx.play("deselect", 0.7, 0.8)
			Juice.medium_tap()
			await _wait(0.12)

		Board.E_MOVE:
			_advance_hint(1)
			await _play_move(event)

		Board.E_POP:
			_advance_hint(2)
			await _play_pop(event["cells"], event["chain"], -1)

		Board.E_SPECIAL_POP:
			var kinds: Array = event["kinds"]
			await _play_pop(event["cells"], 1, kinds[0] if not kinds.is_empty() else -1)

		Board.E_SETTLE:
			var longest := 0.0
			for column in _columns:
				longest = maxf(longest, column.settle())
			if longest > 0.0:
				await _wait(longest)

		Board.E_SCORE:
			_last_score_delta = event["delta"]
			_score_display.set_score(event["value"])
			_score_display.bump()

		Board.E_COMBO:
			_combo.show_combo(event["count"], event["bonus"])
			Sfx.play_combo(event["count"])
			Juice.heavy_tap()
			# Cascades feed the counter now, so a streak can climb well past the
			# handful of moves it used to take. Cap the shake or a long chain
			# rattles the screen harder than game over does.
			_shake(minf(4.0 + float(event["count"]), 11.0))
			_fx.ring(_combo.position, ComboDisplay.TIER_COLORS[
				clampi(event["count"] - 2, 0, ComboDisplay.TIER_COLORS.size() - 1)],
				150.0, 0.5)

		Board.E_ALL_CLEAR:
			_combo.show_all_clear(event["bonus"])
			Sfx.play_combo(5)
			Juice.heavy_tap()
			_shake(8.0)
			_fx.ring(_combo.position, ComboDisplay.ALL_CLEAR_COLOR, 220.0, 0.7)
			await _wait(0.25)

		Board.E_FREEZE:
			_frozen_remaining = event["duration"]
			_time_bar.set_frozen(true)
			_bar_elapsed = 0.0

		Board.E_ROW_ADD:
			if _hint_step >= 2:
				_advance_hint(3)
			await _play_row_add(event["cells"])

		Board.E_GAME_OVER:
			await _play_game_over(event)

func _play_move(event: Dictionary) -> void:
	var source := _columns[event["from"]]
	var target := _columns[event["to"]]
	var node := source.take_top_box()
	if node == null:
		return

	Sfx.play("drop")
	Juice.light_tap()

	# Float above both columns for the duration of the arc.
	var from_global: Vector2 = source.position + node.position
	var to_global: Vector2 = target.position + target.slot_position(event["to_row"])
	source.remove_child(node)
	_board_layer.add_child(node)
	node.position = from_global
	node.z_index = 20
	node.set_glowing(false)

	await node.animate_move_to(to_global).finished

	_board_layer.remove_child(node)
	target.add_child(node)
	node.z_index = 0
	node.position = target.slot_position(target.boxes.size())
	target.boxes.append(node)

func _play_pop(cells: Array, chain: int, special_kind: int) -> void:
	if cells.is_empty():
		return

	# Group by column so rows can be removed high-index-first, matching the board.
	var by_column := {}
	for cell in cells:
		var c: int = cell["col"]
		if not by_column.has(c):
			by_column[c] = []
		by_column[c].append(cell)

	var popped: Array[BoxNode] = []
	for c in by_column:
		var rows: Array = by_column[c]
		rows.sort_custom(func(a, b): return int(a["row"]) > int(b["row"]))
		for cell in rows:
			var node := _columns[c].remove_box_at(cell["row"])
			if node == null:
				continue
			popped.append(node)
			var centre: Vector2 = _columns[c].position + node.centre()
			var kind: int = cell["special"] if cell["special"] != GameConfig.SpecialType.NONE else special_kind
			if kind > 0:
				_fx.special(centre, kind, node.box_size)
			else:
				_fx.pop(centre, node.data.color(), node.box_size)
			node.animate_pop()

	# Float the points off the boxes that earned them.
	if _last_score_delta > 0 and not popped.is_empty():
		var centroid := Vector2.ZERO
		for node in popped:
			centroid += node.get_parent().position + node.centre() \
				if node.get_parent() != null else node.centre()
		centroid /= float(popped.size())
		var tint := Color("#FFD700") if chain >= 2 else Theming.text(0.95)
		_fx.score_popup(centroid, "+%d" % _last_score_delta, tint, Theme_.bold(),
			20 + mini(chain, 4) * 3)
		_last_score_delta = 0

	if special_kind > 0:
		Sfx.play("row_add" if special_kind == GameConfig.SpecialType.ROW_ADDER else "special")
		Juice.heavy_tap()
		_shake(7.0)
	else:
		Sfx.play("pop", 1.0, clampf(1.0 + float(chain - 1) * 0.08, 1.0, 1.4))
		Juice.medium_tap()
		_shake(2.0 + float(chain) * 1.5)

	# A chained pop deserves a beat of hit-stop — it makes the cascade land.
	if chain >= 2 or special_kind > 0:
		Juice.hit_stop(0.05, 0.12)

	await _wait(GameConfig.POP_ANIM)
	for node in popped:
		node.queue_free()

func _play_row_add(cells: Array) -> void:
	Sfx.play("row_add")
	Juice.medium_tap()
	for cell in cells:
		var column := _columns[cell["col"]]
		var node := column.insert_box_below(cell["box"])
		node.animate_spawn()
	var longest := 0.0
	for column in _columns:
		longest = maxf(longest, column.push_up())
	_refresh_column_states()
	if longest > 0.0:
		await _wait(longest)

func _play_game_over(event: Dictionary) -> void:
	_finished = true
	Sfx.play("game_over")
	Juice.heavy_tap()
	_shake(12.0, 0.5)
	await _wait(0.35)

	_dismiss_hint()
	var is_record := Storage.submit_score(event["score"])
	# A continued run ends twice; it is still one run.
	if not board.has_used_continue:
		Storage.record_game_played()
	run_finished.emit(event["score"])

	var overlay: Control = load("res://scenes/game_over_overlay.tscn").instantiate()
	_overlays.add_child(overlay)
	overlay.setup(event["score"], Storage.high_score, is_record,
		Ads.available and board.can_continue())
	overlay.replay_pressed.connect(_on_replay_pressed)
	overlay.menu_pressed.connect(_on_menu_pressed)
	overlay.continue_earned.connect(_on_continue)

## Leaving the game-over panel is the one place an interstitial may appear.
func _on_replay_pressed() -> void:
	await Ads.maybe_show_interstitial(board.has_used_continue)
	_on_replay()

func _on_menu_pressed() -> void:
	await Ads.maybe_show_interstitial(board.has_used_continue)
	exit_to_menu.emit()

## The rewarded second chance: the top of every column pops and play resumes
## with a fresh time bar.
func _on_continue() -> void:
	var removed := board.continue_run()
	if board.is_game_over:
		return
	for child in _overlays.get_children():
		child.queue_free()
	Juice.reset()
	_pending_events.clear()
	_queued_tap = -1
	_holding = false
	_bar_elapsed = 0.0
	_time_bar.progress = 0.0
	_time_bar.set_frozen(false)
	_frozen_remaining = 0.0
	_warned_columns.clear()
	_combo.hide_now()

	if _playing:
		# Cannot happen in practice — the overlay only exists once the timeline
		# has drained — but a rebuild is always correct.
		_resync()
	else:
		_playing = true
		_play_started = _now()
		_last_score_delta = 0
		_fx.ring(_combo.position, Color("#10B981"), 240.0, 0.6)
		await _play_pop(removed, 1, -1)
		_playing = false
	_refresh_column_states()
	_finished = false
	_drain_queued_tap()

# =============================================================================
# First-run hint
# =============================================================================

## Three short lines, each replaced by the next once the player has done what it
## says: move a box, make a match, see a row arrive. Never blocks input, and is
## never shown again after the first run that completes it.
func _show_first_run_hint() -> void:
	_dismiss_hint()
	if Storage.ftue_completed:
		return
	_hint_step = 0
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	var tone := Theming.current.panel
	style.bg_color = Color(tone.r, tone.g, tone.b, 0.92)
	style.set_corner_radius_all(16)
	style.border_color = Theming.outline(0.16)
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 90
	var label := UiKit.label(L.t("ftue_move"), 15, Theming.text(0.9), 0, false)
	label.name = "Text"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(_layout_size.x - 84.0, 0)
	panel.add_child(label)
	add_child(panel)
	_hint = panel
	_place_hint()
	panel.resized.connect(_place_hint)
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.4).set_delay(0.3)

func _place_hint() -> void:
	if _hint == null or not is_instance_valid(_hint):
		return
	var g := _geometry()
	# The upper third of the columns: empty at the start of a run.
	_hint.position = Vector2((_layout_size.x - _hint.size.x) * 0.5,
		float(g["columns_top"]) + float(g["column_height"]) * 0.16)

func _advance_hint(step: int) -> void:
	if _hint == null or not is_instance_valid(_hint) or step <= _hint_step:
		return
	_hint_step = step
	if step >= 3:
		Storage.complete_ftue()
		_dismiss_hint()
		return
	var label: Label = _hint.get_node("Text")
	label.text = L.t("ftue_match") if step == 1 else L.t("ftue_bar")

func _dismiss_hint() -> void:
	if _hint == null or not is_instance_valid(_hint):
		_hint = null
		return
	var old := _hint
	_hint = null
	var tween := old.create_tween()
	tween.tween_property(old, "modulate:a", 0.0, 0.25)
	tween.tween_callback(old.queue_free)

func _refresh_column_states() -> void:
	for c in _columns.size():
		var warning := board.is_column_warning(c)
		_columns[c].set_warning(warning)
		_columns[c].set_selected(board.selected_column == c)
		# Chirp once when a column first enters the danger zone.
		if warning and not _warned_columns.get(c, false):
			Sfx.play("warning")
		_warned_columns[c] = warning

## Unscaled wait, so hit-stop cannot stretch the timeline.
func _wait(seconds: float) -> void:
	if seconds <= 0.0:
		return
	await get_tree().create_timer(seconds, true, false, true).timeout

func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

# =============================================================================
# Per-frame: the time bar, the freeze countdown and the watchdog
# =============================================================================

func _process(delta: float) -> void:
	if _finished or _paused:
		return

	if _playing and _now() - _play_started > TIMELINE_WATCHDOG:
		push_error("Timeline watchdog fired — resynchronising the view.")
		_playing = false
		_pending_events.clear()
		_queued_tap = -1
		_resync()
		return

	if _frozen_remaining > 0.0:
		_frozen_remaining -= delta
		if _frozen_remaining <= 0.0:
			_frozen_remaining = 0.0
			_time_bar.set_frozen(false)
		return

	var multiplier := GameConfig.HOLD_SPEED_MULTIPLIER if _holding else 1.0
	_bar_elapsed += delta * multiplier
	var duration := board.time_bar_duration()
	_time_bar.progress = _bar_elapsed / duration

	if _bar_elapsed >= duration:
		_bar_elapsed = 0.0
		_time_bar.progress = 0.0
		if not _playing:
			_run_timeline(board.add_row())

# =============================================================================
# Screen shake
# =============================================================================

func _shake(strength: float, duration: float = 0.22) -> void:
	var tween := create_tween()
	var steps := maxi(int(duration / 0.03), 3)
	for i in steps:
		var falloff: float = 1.0 - float(i) / float(steps)
		var offset := Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength) * 0.6) * falloff
		tween.tween_property(_board_layer, "position", _board_origin + offset, 0.03)
	tween.tween_property(_board_layer, "position", _board_origin, 0.04)

# =============================================================================
# Pause / restart
# =============================================================================

func pause_game() -> void:
	if _paused or _finished:
		return
	_paused = true
	_holding = false
	get_tree().paused = true
	var overlay: Control = load("res://scenes/pause_overlay.tscn").instantiate()
	_overlays.add_child(overlay)
	overlay.resume_pressed.connect(_on_resume.bind(overlay))
	overlay.menu_pressed.connect(func() -> void:
		get_tree().paused = false
		exit_to_menu.emit())

func _on_resume(overlay: Control) -> void:
	overlay.queue_free()
	get_tree().paused = false
	_paused = false
	# Tweens stop with the tree, so a timeline caught mid-flight by the pause
	# has not been running: do not let the time spent paused count against it.
	_play_started = _now()
	if _needs_resync and not _playing:
		_needs_resync = false
		_resync()

func _on_replay() -> void:
	for child in _overlays.get_children():
		child.queue_free()
	Juice.reset()
	board = Board.new(column_count, color_count)
	board.high_score = Storage.high_score
	_warned_columns.clear()
	_start_run()
