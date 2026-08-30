extends Control
## Title screen: logo, column and colour pickers, play, best score, settings.

signal play_pressed(column_count: int, color_count: int)

var _columns := 3
var _colors := 3
var _column_picker: Control
var _color_picker: Control

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_columns = Storage.last_column_count
	_colors = Storage.last_color_count

	var background := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/background.gdshader")
	material.set_shader_parameter("aspect",
		get_viewport_rect().size.x / maxf(get_viewport_rect().size.y, 1.0))
	background.material = material
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", int(_safe_top()) + 8)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	margin.add_child(column)

	column.add_child(_flex(2))
	column.add_child(_logo())
	column.add_child(_gap(10))
	column.add_child(UiKit.label("MATCH • POP • SURVIVE", 13, Color(1, 1, 1, 0.35), 4))
	column.add_child(_flex(2))

	_column_picker = _picker("SÜTUN", [3, 4, 5], _columns,
		func(v: int) -> void: _columns = v)
	column.add_child(_column_picker)
	column.add_child(_gap(14))
	_color_picker = _picker("RENK", [3, 4, 5], _colors,
		func(v: int) -> void: _colors = v)
	column.add_child(_color_picker)

	column.add_child(_gap(30))

	var play := UiKit.button("OYNA", UiKit.ACCENT)
	play.custom_minimum_size = Vector2(220, 62)
	play.add_theme_font_size_override("font_size", 22)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(func() -> void:
		Storage.remember_mode(_columns, _colors)
		play_pressed.emit(_columns, _colors))
	column.add_child(play)
	_breathe(play)

	column.add_child(_gap(34))
	if Storage.high_score > 0:
		column.add_child(_best_badge(Storage.high_score))
	column.add_child(_flex(1))

	# Settings sits in the top-right corner, outside the centred column.
	var settings := UiKit.icon_button("settings")
	# Positioned directly, with default top-left anchors: combining an anchor
	# preset with a manual position pushes the button off-screen.
	settings.position = Vector2(get_viewport_rect().size.x - 56.0, _safe_top() + 8.0)
	settings.pressed.connect(_open_settings)
	add_child(settings)

	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _safe_top() -> float:
	var window := DisplayServer.window_get_size()
	if window.y <= 0:
		return 12.0
	var safe := DisplayServer.get_display_safe_area()
	var scale_y: float = get_viewport_rect().size.y / float(window.y)
	return maxf(float(safe.position.y) * scale_y, 12.0)

func _gap(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c

func _flex(stretch: int) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = float(stretch)
	return c

## "TRIPOP" in the three box colours — the logo is the game's palette.
func _logo() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	var letters := "TRIPOP"
	var palette := [
		Color("#3B82F6"), Color("#5B7BF6"), Color("#8B5CF6"),
		Color("#EF4444"), Color("#F27C25"), Color("#F59E0B"),
	]
	for i in letters.length():
		var l := UiKit.label(letters[i], 62, palette[i], 4)
		l.add_theme_constant_override("outline_size", 0)
		row.add_child(l)
		# Each letter drifts on its own phase, so the title never sits still.
		var tween := l.create_tween().set_loops()
		tween.tween_interval(float(i) * 0.09)
		tween.tween_property(l, "position:y", -6.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
		tween.tween_property(l, "position:y", 6.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
	return row

func _picker(title: String, values: Array, selected: int, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)

	var label := UiKit.label(title, 11, Color(1, 1, 1, 0.4), 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size = Vector2(56, 0)
	row.add_child(label)

	var group := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.06)
	style.set_corner_radius_all(14)
	style.border_color = Color(1, 1, 1, 0.08)
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	group.add_theme_stylebox_override("panel", style)
	row.add_child(group)

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 0)
	group.add_child(options)

	var buttons: Array[Button] = []
	for value in values:
		var b := Button.new()
		b.text = str(value)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(48, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Theme_.bold())
		b.add_theme_font_size_override("font_size", 16)
		_style_option(b, value == selected)
		b.pressed.connect(func() -> void:
			Sfx.play("tap", 0.7)
			Juice.light_tap()
			on_change.call(value)
			for other in buttons:
				_style_option(other, other.text == str(value))
			UiKit._scale_to(b, Vector2.ONE, 0.2, Tween.TRANS_BACK)
			b.scale = Vector2(0.9, 0.9))
		options.add_child(b)
		buttons.append(b)
	return row

func _style_option(b: Button, selected: bool) -> void:
	b.add_theme_color_override("font_color",
		Color.WHITE if selected else Color(1, 1, 1, 0.4))
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(UiKit.ACCENT.r, UiKit.ACCENT.g, UiKit.ACCENT.b, 0.85) \
			if selected else Color(0, 0, 0, 0)
		style.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state, style)

func _best_badge(value: int) -> Control:
	var badge := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.06)
	style.set_corner_radius_all(12)
	style.border_color = Color(1, 1, 1, 0.08)
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	badge.add_theme_stylebox_override("panel", style)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	badge.add_child(row)

	var trophy := UiKit._IconGlyph.new()
	trophy.kind = "trophy"
	trophy.color = Color(1.0, 0.76, 0.03, 0.75)
	trophy.custom_minimum_size = Vector2(20, 20)
	row.add_child(trophy)
	row.add_child(UiKit.label(str(value), 18, Color(1, 1, 1, 0.7)))
	return badge

func _breathe(node: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(node):
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween().set_loops()
	tween.tween_property(node, "scale", Vector2(1.04, 1.04), 1.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, "scale", Vector2(0.97, 0.97), 1.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _open_settings() -> void:
	var sheet: Control = load("res://scenes/settings_sheet.tscn").instantiate()
	add_child(sheet)
