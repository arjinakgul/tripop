extends Control
## Pause modal: settings, resume, back to the menu.

signal resume_pressed()
signal menu_pressed()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.fill_viewport(self)
	_build()
	# The theme is changed from inside this panel, so it has to restyle itself.
	Theming.changed.connect(_rebuild)

func _rebuild() -> void:
	for child in get_children():
		if child is Control or child is CenterContainer:
			child.queue_free()
	_build()

func _build() -> void:
	var backdrop := UiKit.backdrop(0.62)
	add_child(backdrop)

	var centre := CenterContainer.new()
	add_child(centre)
	UiKit.fill_viewport(centre)

	var panel := UiKit.panel(24)
	panel.custom_minimum_size = Vector2(312, 0)
	centre.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	column.add_child(UiKit.label(L.t("paused"), 22, Theming.text(0.92), 4))
	column.add_child(_spacer(2))
	column.add_child(SettingsPanel.new())
	column.add_child(_spacer(2))

	var resume := UiKit.button(L.t("resume"), UiKit.accent())
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	column.add_child(resume)

	var menu := UiKit.button(L.t("main_menu"), Theming.surface(0.16), Theming.text(0.85))
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	column.add_child(menu)

	UiKit.animate_in(panel, backdrop)

func _spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c
