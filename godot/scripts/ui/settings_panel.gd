class_name SettingsPanel
extends VBoxContainer
## The settings controls, shared by the settings sheet and the pause overlay so
## both surfaces always offer the same options.

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_build()
	Theming.changed.connect(_rebuild)

func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_build()

func _build() -> void:
	add_child(_toggle(L.t("sound"), Storage.sound_enabled,
		func(on: bool) -> void: Storage.set_sound_enabled(on)))
	add_child(_toggle(L.t("haptics"), Storage.haptics_enabled,
		func(on: bool) -> void:
			Storage.set_haptics_enabled(on)
			if on:
				Juice.medium_tap()))
	add_child(_toggle(L.t("colorblind"), Storage.colorblind_shapes,
		func(on: bool) -> void: Storage.set_colorblind_shapes(on)))
	add_child(_theme_picker())
	# Where a consent form applies (GDPR regions), the player must be able to
	# reopen it. Google requires the entry point; it is hidden everywhere else.
	if Ads.has_privacy_options():
		var privacy := UiKit.button(L.t("privacy_options"), Theming.surface(0.10),
			Theming.text(0.7))
		privacy.add_theme_font_size_override("font_size", 13)
		privacy.custom_minimum_size = Vector2(0, 44)
		privacy.pressed.connect(func() -> void: Ads.show_privacy_options())
		add_child(privacy)

func _row_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Theming.surface(0.07)
	style.set_corner_radius_all(14)
	style.border_color = Theming.outline(0.10)
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 10
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style

func _toggle(text: String, initial: bool, on_change: Callable) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())

	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	row.add_child(box)

	var label := UiKit.label(text, 15, Theming.text(0.78), 0, false)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(label)

	var toggle := CheckButton.new()
	toggle.button_pressed = initial
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.add_theme_color_override("icon_normal_color", Theming.text(0.6))
	toggle.toggled.connect(func(on: bool) -> void:
		Sfx.play("tap", 0.7)
		on_change.call(on))
	box.add_child(toggle)
	return row

## Swatch-per-theme, so the choice is made by looking rather than by reading.
func _theme_picker() -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	row.add_child(column)

	var label := UiKit.label(L.t("theme"), 15, Theming.text(0.78), 0, false)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(label)

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 8)
	column.add_child(options)

	for theme in GameTheme.all():
		options.add_child(_swatch(theme))
	return row

func _swatch(theme: GameTheme) -> Control:
	var selected: bool = theme.id == Theming.current.id

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = L.t("theme_" + theme.id)

	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = theme.bg_mid
		style.set_corner_radius_all(12)
		style.border_color = Theming.current.accent if selected else Theming.outline(0.18)
		style.set_border_width_all(3 if selected else 1)
		button.add_theme_stylebox_override(state, style)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(content)

	# Three of the theme's own box colours — what the board will actually look like.
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 4)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(dots)
	for i in 3:
		var chip := ColorRect.new()
		chip.color = theme.boxes[i]
		chip.custom_minimum_size = Vector2(12, 8)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(chip)

	var name_label := UiKit.label(L.t("theme_" + theme.id), 10,
		Color(theme.text.r, theme.text.g, theme.text.b, 0.85), 0, false)
	content.add_child(name_label)

	button.pressed.connect(func() -> void:
		Sfx.play("tap", 0.7)
		Juice.light_tap()
		Theming.set_theme(theme.id))
	UiKit.add_press_feedback(button)
	return button
