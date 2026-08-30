extends Control
## End-of-run modal: the score, whether it beat the record, and what to do next.

signal replay_pressed()
signal menu_pressed()

var _score_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.fill_viewport(self)

func setup(score: int, high_score: int, is_record: bool) -> void:
	var backdrop := UiKit.backdrop(Color(0.02, 0.02, 0.07, 0.72))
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
	_score_label = UiKit.label("0", 60, Color.WHITE)
	_score_label.add_theme_constant_override("outline_size", 10)
	_score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	column.add_child(_score_label)
	column.add_child(UiKit.label("PUAN", 12, Color(1, 1, 1, 0.4), 4))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	column.add_child(gap)

	if is_record:
		column.add_child(_record_badge())
	else:
		column.add_child(UiKit.label("EN İYİ: %d" % high_score, 14, Color(1, 1, 1, 0.4), 0, false))

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 22)
	column.add_child(gap2)

	var replay := UiKit.button("TEKRAR OYNA", UiKit.ACCENT)
	replay.pressed.connect(func() -> void: replay_pressed.emit())
	column.add_child(replay)

	var menu := UiKit.button("ANA MENÜ", Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.85))
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	column.add_child(menu)

	UiKit.animate_in(panel, backdrop)
	_count_up(score)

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
	badge.add_child(UiKit.label("YENİ REKOR!", 16, Color("#FFE082"), 2))

	# Gentle breathing so the record reads as a celebration.
	badge.pivot_offset = Vector2(80, 20)
	var tween := badge.create_tween().set_loops()
	tween.tween_property(badge, "modulate", Color(1.15, 1.15, 1.15, 1.0), 0.7) \
		.set_trans(Tween.TRANS_SINE)
	tween.tween_property(badge, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
	return badge
