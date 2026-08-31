extends Control
## Title screen. One decision to make: play.
##
## The column and colour pickers are gone — the game ships as 4x4 — so the
## screen is built around the logo and a single large button, with a live row of
## real game boxes standing in for the artwork the pickers used to occupy.

signal play_pressed()

const LOGO_COLORS: Array[Color] = [
	Color("#3B82F6"), Color("#5B7BF6"), Color("#8B5CF6"),
	Color("#EF4444"), Color("#F27C25"), Color("#F59E0B"),
]

func _ready() -> void:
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

	column.add_child(_flex(3))
	column.add_child(_logo())
	column.add_child(_gap(10))
	column.add_child(UiKit.label("MATCH • POP • SURVIVE", 13, Color(1, 1, 1, 0.35), 4))
	column.add_child(_flex(2))

	# A row of real game boxes, so the menu shows what the game looks like.
	column.add_child(_box_showcase())
	column.add_child(_flex(2))

	var play := UiKit.button("OYNA", UiKit.ACCENT)
	play.custom_minimum_size = Vector2(240, 68)
	play.add_theme_font_size_override("font_size", 24)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(func() -> void: play_pressed.emit())
	column.add_child(play)
	_breathe(play)

	column.add_child(_gap(28))
	if Storage.high_score > 0:
		column.add_child(_best_badge(Storage.high_score))
	else:
		column.add_child(UiKit.label("Üç aynı rengi üst üste getir", 14,
			Color(1, 1, 1, 0.32), 0, false))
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
	for i in letters.length():
		var l := UiKit.label(letters[i], 62, LOGO_COLORS[i], 4)
		row.add_child(l)
		# Each letter drifts on its own phase, so the title never sits still.
		var tween := l.create_tween().set_loops()
		tween.tween_interval(float(i) * 0.09)
		tween.tween_property(l, "position:y", -6.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
		tween.tween_property(l, "position:y", 6.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
	return row

## Four boxes drawn with the real in-game shader, bobbing gently. Shows a new
## player what they are about to match before they press anything.
func _box_showcase() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 86)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var host := Node2D.new()
	holder.add_child(host)

	var box_w := 62.0
	var box_h := 34.0
	var spacing := 10.0
	var total := float(GameConfig.COLOR_COUNT) * box_w + float(GameConfig.COLOR_COUNT - 1) * spacing

	holder.resized.connect(func() -> void:
		host.position = Vector2((holder.size.x - total) * 0.5, 20.0))

	for i in GameConfig.COLOR_COUNT:
		var node := BoxNode.new()
		host.add_child(node)
		node.setup(BoxData.new(i), box_w, box_h)
		node.position = Vector2(float(i) * (box_w + spacing), 0.0)
		var tween := node.create_tween().set_loops()
		tween.tween_interval(float(i) * 0.14)
		tween.tween_property(node, "position:y", -9.0, 0.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
		tween.tween_property(node, "position:y", 9.0, 0.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).as_relative()
	return holder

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
