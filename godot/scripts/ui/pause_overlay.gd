extends Control
## Pause modal: resume, sound and haptics toggles, back to the menu.

signal resume_pressed()
signal menu_pressed()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.fill_viewport(self)

	var backdrop := UiKit.backdrop(Color(0.02, 0.02, 0.07, 0.62))
	add_child(backdrop)

	var centre := CenterContainer.new()
	add_child(centre)
	UiKit.fill_viewport(centre)

	var panel := UiKit.panel(24)
	panel.custom_minimum_size = Vector2(300, 0)
	centre.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	column.add_child(UiKit.label("DURAKLATILDI", 22, Color(1, 1, 1, 0.9), 4))
	column.add_child(_spacer(6))

	column.add_child(_toggle_row("Ses Efektleri", Storage.sound_enabled,
		func(on: bool) -> void: Storage.set_sound_enabled(on)))
	column.add_child(_toggle_row("Titreşim", Storage.haptics_enabled,
		func(on: bool) -> void:
			Storage.set_haptics_enabled(on)
			if on:
				Juice.medium_tap()))
	column.add_child(_toggle_row("Renk Körü Modu", Storage.colorblind_shapes,
		func(on: bool) -> void: Storage.set_colorblind_shapes(on)))

	column.add_child(_spacer(6))

	var resume := UiKit.button("DEVAM ET", UiKit.ACCENT)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	column.add_child(resume)

	var menu := UiKit.button("ANA MENÜ", Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.85))
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	column.add_child(menu)

	UiKit.animate_in(panel, backdrop)

func _spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c

func _toggle_row(text: String, initial: bool, on_change: Callable) -> Control:
	var row := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.06)
	style.set_corner_radius_all(14)
	style.border_color = Color(1, 1, 1, 0.08)
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	row.add_theme_stylebox_override("panel", style)

	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	row.add_child(box)

	var label := UiKit.label(text, 15, Color(1, 1, 1, 0.75), 0, false)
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
