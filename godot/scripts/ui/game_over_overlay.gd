extends Control
## End-of-run modal: the score, whether it beat the record, and what to do next.

signal replay_pressed()
signal menu_pressed()
## The player watched a rewarded ad to the end and earned the second chance.
signal continue_earned()

var _score_label: Label
var _continue: Button
var _note: Label
var _buttons: Array[Button] = []
var _busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.fill_viewport(self)

## `can_continue` offers the rewarded second chance; the caller decides (once per
## run, and only where ads exist at all).
func setup(score: int, high_score: int, is_record: bool, can_continue: bool = false) -> void:
	var backdrop := UiKit.backdrop(0.72)
	add_child(backdrop)

	var centre := CenterContainer.new()
	add_child(centre)
	UiKit.fill_viewport(centre)

	var panel := UiKit.panel(28)
	panel.custom_minimum_size = Vector2(310, 0)
	centre.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	# The score counts up rather than appearing, so the number lands as a result.
	_score_label = UiKit.label("0", 60, Theming.text(1.0))
	_score_label.add_theme_constant_override("outline_size", 10)
	_score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	column.add_child(_score_label)
	column.add_child(UiKit.label(L.t("score"), 12, Theming.text(0.4), 4))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	column.add_child(gap)

	if is_record:
		column.add_child(_record_badge())
	else:
		column.add_child(UiKit.label(L.t("best_value") % high_score, 14,
			Theming.text(0.4), 0, false))

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 22)
	column.add_child(gap2)

	if can_continue:
		_continue = UiKit.button("", Color("#10B981"))
		_continue.pressed.connect(_on_continue_pressed)
		column.add_child(_continue)
		_buttons.append(_continue)
		_note = UiKit.label(L.t("continue_note"), 11, Theming.text(0.45), 0, false)
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_note.custom_minimum_size = Vector2(250, 0)
		column.add_child(_note)
		var gap3 := Control.new()
		gap3.custom_minimum_size = Vector2(0, 6)
		column.add_child(gap3)
		Ads.rewarded_ready_changed.connect(_refresh_continue)
		_refresh_continue()

	var replay := UiKit.button(L.t("play_again"), UiKit.accent())
	replay.pressed.connect(func() -> void: _leave(replay_pressed))
	column.add_child(replay)
	_buttons.append(replay)

	var menu := UiKit.button(L.t("main_menu"), Theming.surface(0.16), Theming.text(0.85))
	menu.pressed.connect(func() -> void: _leave(menu_pressed))
	column.add_child(menu)
	_buttons.append(menu)

	UiKit.animate_in(panel, backdrop)
	_count_up(score)

## Replay and menu may be followed by an interstitial, so the panel locks on the
## first press — a second tap must not start two runs or two ads.
func _leave(which: Signal) -> void:
	if _busy:
		return
	_set_busy(true)
	which.emit()

func _on_continue_pressed() -> void:
	if _busy or not Ads.is_rewarded_ready():
		return
	_set_busy(true)
	_continue.text = L.t("ad_opening")
	var earned: bool = await Ads.show_rewarded()
	if not is_inside_tree():
		return
	if earned:
		continue_earned.emit()
		return
	# Closed early, or the ad failed to present: the run is still over, and the
	# player can try again once the next ad has loaded.
	_set_busy(false)
	_note.text = L.t("ad_failed")
	_refresh_continue()

func _refresh_continue() -> void:
	if _continue == null or _busy:
		return
	var ready := Ads.is_rewarded_ready()
	_continue.text = L.t("continue_ad") if ready else L.t("ad_loading")
	_continue.disabled = not ready
	_continue.modulate.a = 1.0 if ready else 0.5

func _set_busy(value: bool) -> void:
	_busy = value
	for b in _buttons:
		b.disabled = value
		b.modulate.a = 0.55 if value else 1.0

func _count_up(target: int) -> void:
	if target <= 0:
		_score_label.text = "0"
		return
	var tween := create_tween()
	tween.tween_method(
		func(v: float) -> void:
			if is_instance_valid(_score_label):
				_score_label.text = str(int(v)),
		0.0, float(target), 0.8) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.15)

func _record_badge() -> Control:
	var badge := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.76, 0.03, 0.20)
	style.set_corner_radius_all(12)
	style.border_color = Color(1.0, 0.76, 0.03, 0.45)
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	badge.add_theme_stylebox_override("panel", style)
	badge.add_child(UiKit.label(L.t("new_record"), 16, Color("#FFE082"), 2))

	# Gentle breathing so the record reads as a celebration.
	badge.pivot_offset = Vector2(80, 20)
	var tween := badge.create_tween().set_loops()
	tween.tween_property(badge, "modulate", Color(1.15, 1.15, 1.15, 1.0), 0.7) \
		.set_trans(Tween.TRANS_SINE)
	tween.tween_property(badge, "modulate", Theming.text(1.0), 0.7).set_trans(Tween.TRANS_SINE)
	return badge
