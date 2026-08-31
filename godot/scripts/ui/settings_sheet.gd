extends Control
## Bottom sheet from the menu's gear button.

func _ready() -> void:
	UiKit.fill_viewport(self)

	var backdrop := UiKit.backdrop(Color(0, 0, 0, 0.45))
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and event.pressed:
			_dismiss())
	add_child(backdrop)

	var sheet := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1a1a3e")
	style.bg_color.a = 0.97
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 24
	style.border_color = Color(1, 1, 1, 0.1)
	style.border_width_top = 1
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 16
	style.content_margin_bottom = 34
	sheet.add_theme_stylebox_override("panel", style)
	sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(sheet)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	sheet.add_child(column)

	var grabber := ColorRect.new()
	grabber.color = Color(1, 1, 1, 0.2)
	grabber.custom_minimum_size = Vector2(40, 4)
	grabber.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grabber)

	column.add_child(UiKit.label("AYARLAR", 14, Color(1, 1, 1, 0.7), 4))

	column.add_child(_toggle("Ses Efektleri", Storage.sound_enabled,
		func(on: bool) -> void: Storage.set_sound_enabled(on)))
	column.add_child(_toggle("Titreşim", Storage.haptics_enabled,
		func(on: bool) -> void:
			Storage.set_haptics_enabled(on)
			if on:
				Juice.medium_tap()))
	column.add_child(_toggle("Renk Körü Modu", Storage.colorblind_shapes,
		func(on: bool) -> void: Storage.set_colorblind_shapes(on)))

	var close := UiKit.button("KAPAT", Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.85))
	close.pressed.connect(_dismiss)
	column.add_child(close)

	# Slide up from below.
	await get_tree().process_frame
	if not is_instance_valid(sheet):
		return
	var travel: float = sheet.size.y
	sheet.position.y += travel
	backdrop.modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sheet, "position:y", sheet.position.y - travel, 0.32) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(backdrop, "modulate:a", 1.0, 0.2)

func _toggle(text: String, initial: bool, on_change: Callable) -> Control:
	var row := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.06)
	style.set_corner_radius_all(14)
	style.border_color = Color(1, 1, 1, 0.08)
	style.set_border_width_all(1)
	style.content_margin_left = 16
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	row.add_theme_stylebox_override("panel", style)

	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	row.add_child(box)

	var label := UiKit.label(text, 16, Color(1, 1, 1, 0.75), 0, false)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(label)

	var toggle := CheckButton.new()
	toggle.button_pressed = initial
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.toggled.connect(func(on: bool) -> void:
		Sfx.play("tap", 0.7)
		on_change.call(on))
	box.add_child(toggle)
	return row

func _dismiss() -> void:
	Sfx.play("deselect", 0.6)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.18)
	tween.tween_callback(queue_free)
