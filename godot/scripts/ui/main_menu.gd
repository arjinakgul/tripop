extends Control
## Title screen. One decision to make: play.
##
## The column and colour pickers are gone — the game ships as 4x4 — so the
## screen is built around the logo and a single large button, with a live row of
## real game boxes standing in for the artwork the pickers used to occupy.

signal play_pressed(column_count: int, color_count: int)

## Six letters blended across the theme's own box palette, so the wordmark
## restyles with everything else.
static func _logo_colors() -> Array[Color]:
	var boxes := Theming.current.boxes
	var stops: Array[Color] = [boxes[0], boxes[4], boxes[1], boxes[2]]
	var out: Array[Color] = []
	for i in 6:
		var t: float = float(i) / 5.0 * float(stops.size() - 1)
		var lo: int = clampi(int(floor(t)), 0, stops.size() - 1)
		var hi: int = clampi(lo + 1, 0, stops.size() - 1)
		out.append(stops[lo].lerp(stops[hi], t - float(lo)))
	return out

var _columns_choice := GameConfig.COLUMN_COUNT
var _colors_choice := GameConfig.COLOR_COUNT
var _showcase: Control

func _ready() -> void:
	_columns_choice = Storage.last_column_count
	_colors_choice = Storage.last_color_count

	var background := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/background.gdshader")
	Theming.style_background(material, 1.0,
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
	column.add_child(UiKit.label("MATCH • POP • SURVIVE", 13, Theming.text(0.35), 4))
	column.add_child(_flex(2))

	# A row of real game boxes — a live preview of the colour count chosen below.
	_showcase = _box_showcase()
	column.add_child(_showcase)
	column.add_child(_flex(1))

	column.add_child(_picker("SÜTUN", _columns_choice, func(v: int) -> void:
		_columns_choice = v))
	column.add_child(_gap(12))
	column.add_child(_picker("RENK", _colors_choice, func(v: int) -> void:
		_colors_choice = v
		_rebuild_showcase()))
	column.add_child(_flex(1))

	var play := UiKit.button("OYNA", UiKit.accent())
	play.custom_minimum_size = Vector2(240, 68)
	play.add_theme_font_size_override("font_size", 24)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(func() -> void:
		Storage.remember_mode(_columns_choice, _colors_choice)
		play_pressed.emit(_columns_choice, _colors_choice))
	column.add_child(play)
	_breathe(play)

	column.add_child(_gap(22))
	if Storage.high_score > 0:
		column.add_child(_best_badge(Storage.high_score))
	else:
		column.add_child(UiKit.label("Üç aynı rengi üst üste getir", 14,
			Theming.text(0.32), 0, false))
	column.add_child(_flex(1))

	var settings := UiKit.icon_button("settings")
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

## "TRIPOP" in the box palette — the logo is the game's colours.
func _logo() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	var letters := "TRIPOP"
	var palette := _logo_colors()
	for i in letters.length():
		var l := UiKit.label(letters[i], 62, palette[i], 4)
		row.add_child(l)
		# Each letter drifts on its own phase, so the title never sits still.
		var tween := l.create_tween().set_loops()
		tween.tween_interval(float(i) * 0.09)
		tween.tween_property(l, "position:y", -6.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
		tween.tween_property(l, "position:y", 6.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
	return row

## Boxes drawn with the real in-game shader, bobbing gently. A live preview of
## the colour count picked below — choose 5 and a fifth box appears.
func _box_showcase() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 74)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var host := Node2D.new()
	host.name = "Host"
	holder.add_child(host)
	holder.resized.connect(func() -> void: _layout_showcase(holder, host))
	_populate_showcase(host)
	_layout_showcase(holder, host)
	return holder

func _populate_showcase(host: Node2D) -> void:
	for child in host.get_children():
		child.queue_free()
	var box_w := _showcase_box_width()
	for i in _colors_choice:
		var node := BoxNode.new()
		host.add_child(node)
		node.setup(BoxData.new(i), box_w, 32.0)
		node.position = Vector2(float(i) * (box_w + 9.0), 0.0)
		var tween := node.create_tween().set_loops()
		tween.tween_interval(float(i) * 0.13)
		tween.tween_property(node, "position:y", -8.0, 0.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
		tween.tween_property(node, "position:y", 8.0, 0.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()

func _showcase_box_width() -> float:
	# Narrow the boxes as the count grows so the row keeps the same footprint.
	return 62.0 if _colors_choice <= 3 else (54.0 if _colors_choice == 4 else 46.0)

func _layout_showcase(holder: Control, host: Node2D) -> void:
	var box_w := _showcase_box_width()
	var total := float(_colors_choice) * box_w + float(_colors_choice - 1) * 9.0
	host.position = Vector2((holder.size.x - total) * 0.5, 18.0)

func _rebuild_showcase() -> void:
	if _showcase == null:
		return
	var host: Node2D = _showcase.get_node_or_null("Host")
	if host == null:
		return
	_populate_showcase(host)
	_layout_showcase(_showcase, host)

## 3 / 4 / 5 segmented picker.
func _picker(title: String, selected: int, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)

	var label := UiKit.label(title, 11, Theming.text(0.45), 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size = Vector2(56, 0)
	row.add_child(label)

	var group := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Theming.surface(0.07)
	style.set_corner_radius_all(14)
	style.border_color = Theming.outline(0.10)
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	group.add_theme_stylebox_override("panel", style)
	row.add_child(group)

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 0)
	group.add_child(options)

	var buttons: Array[Button] = []
	for value in [3, 4, 5]:
		var b := Button.new()
		b.text = str(value)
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
			b.scale = Vector2(0.9, 0.9)
			UiKit._scale_to(b, Vector2.ONE, 0.2, Tween.TRANS_BACK))
		options.add_child(b)
		buttons.append(b)
	return row

func _style_option(b: Button, selected: bool) -> void:
	b.add_theme_color_override("font_color",
		Theming.text(1.0) if selected else Theming.text(0.45))
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		var accent := UiKit.accent()
		style.bg_color = Color(accent.r, accent.g, accent.b, 0.9) \
			if selected else Color(0, 0, 0, 0)
		style.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state, style)

func _best_badge(value: int) -> Control:
	var badge := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Theming.surface(0.07)
	style.set_corner_radius_all(12)
	style.border_color = Theming.outline(0.10)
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
	row.add_child(UiKit.label(str(value), 18, Theming.text(0.7)))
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
