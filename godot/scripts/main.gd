extends MarginContainer
## Root. Owns the screen swap between the menu and a run.
##
## A Container, not a plain Node or Control: a Container fits its children to
## its own rect on every layout pass, so a screen added during _ready() — before
## the root has been sized — still ends up filling the viewport. A plain Control
## does not lay out its children, and the screens collapsed to 0x0.

var _current: Node = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Cap at the display's refresh rate; on a ProMotion iPhone that means the
	# game runs at 120Hz instead of Flutter's default 60.
	Engine.max_fps = 0
	DisplayServer.screen_set_keep_on(false)
	# The menu bakes theme colours into its widgets, and has no run to lose.
	# The game restyles itself in place instead.
	Theming.changed.connect(func() -> void:
		if _current != null and _current.has_signal("play_pressed"):
			_show_menu())
	_show_menu()

func _show_menu() -> void:
	_swap(load("res://scenes/main_menu.tscn").instantiate())
	_current.play_pressed.connect(_start_game)

func _start_game(columns: int, colors: int) -> void:
	var game: Control = load("res://scenes/game.tscn").instantiate()
	game.configure(columns, colors)
	_swap(game)
	_current.exit_to_menu.connect(_show_menu)

func _swap(next: Node) -> void:
	if _current != null:
		_current.queue_free()
	_current = next
	add_child(next)

func _notification(what: int) -> void:
	# Auto-pause when the app goes to the background, so a phone call cannot cost
	# a run. Flutter got this via the widget lifecycle; here it is explicit.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if _current != null and _current.has_method("pause_game"):
			_current.pause_game()
	# Android's back button: a run pauses instead of being thrown away; from the
	# menu it leaves the app, as the system default would.
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _current != null and _current.has_method("pause_game"):
			_current.pause_game()
		else:
			get_tree().quit()
