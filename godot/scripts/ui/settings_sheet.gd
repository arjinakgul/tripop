extends Control
## Bottom sheet from the menu's gear button.

func _ready() -> void:
	UiKit.fill_viewport(self)
	_build()
	Theming.changed.connect(_rebuild)

func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_build(false)

func _build(animate: bool = true) -> void:
	var backdrop := UiKit.backdrop(0.5)
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and event.pressed:
			_dismiss())
	add_child(backdrop)

	var sheet := PanelContainer.new()
	var style := StyleBoxFlat.new()
	var panel := Theming.current.panel
	style.bg_color = Color(panel.r, panel.g, panel.b, 0.97)
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 24
	style.border_color = Theming.outline(0.12)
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
	grabber.color = Theming.text(0.22)
	grabber.custom_minimum_size = Vector2(40, 4)
	grabber.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grabber)

	column.add_child(UiKit.label(L.t("settings"), 14, Theming.text(0.72), 4))
	column.add_child(SettingsPanel.new())

	var close := UiKit.button(L.t("close"), Theming.surface(0.16), Theming.text(0.85))
	close.pressed.connect(_dismiss)
	column.add_child(close)

	if not animate:
		return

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

func _dismiss() -> void:
	Sfx.play("deselect", 0.6)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.18)
	tween.tween_callback(queue_free)
