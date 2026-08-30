class_name ColumnNode
extends Node2D
## One column: the glass panel plus the stack of boxes that live inside it.
## Owns only presentation — the authoritative stack is Board.columns.

const SPACING := 4.0       ## gap between columns
const BOX_PADDING := 5.0   ## inset of a box from the column's edges
const PANEL_PAD := 10.0    ## quad margin so the glow can spill outside

static var _shader: Shader = preload("res://shaders/column.gdshader")

signal pressed(column_index: int)
signal hold_changed(is_holding: bool)

var column_index := 0
var column_size := Vector2(120.0, 700.0)
var box_height := 34.0
var boxes: Array[BoxNode] = []

var _panel: ColorRect
var _material: ShaderMaterial
var _phase := 0.0
var _selected := false
var _warning := false
var _touch_index := -1

func setup(index: int, width: float, height: float, p_box_height: float) -> void:
	column_index = index
	column_size = Vector2(width, height)
	box_height = p_box_height

	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("quad_size", column_size + Vector2(PANEL_PAD, PANEL_PAD) * 2.0)
	_material.set_shader_parameter("pad", PANEL_PAD)
	_material.set_shader_parameter("radius", 16.0)

	_panel = ColorRect.new()
	_panel.material = _material
	_panel.size = column_size + Vector2(PANEL_PAD, PANEL_PAD) * 2.0
	_panel.position = Vector2(-PANEL_PAD, -PANEL_PAD)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Draw order comes from tree order: the panel is added before any box, so it
	# sits behind them. A negative z_index would push it behind the screen
	# background too (z_index is relative to the parent) and it would vanish.
	add_child(_panel)

func _process(delta: float) -> void:
	if _warning or _selected:
		_phase += delta * 4.0
		_material.set_shader_parameter("phase", _phase)

func box_width() -> float:
	return column_size.x - BOX_PADDING * 2.0

## Top-left of the slot at `row`, in this column's local space.
## Row 0 is the bottom of the column, matching the board's indexing.
func slot_position(row: int) -> Vector2:
	return Vector2(BOX_PADDING, column_size.y - float(row + 1) * (box_height + BoxNode.GAP))

func slot_centre(row: int) -> Vector2:
	return slot_position(row) + Vector2(box_width(), box_height) * 0.5

func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value
	var tween := create_tween()
	tween.tween_method(
		func(v: float) -> void: _material.set_shader_parameter("selected", v),
		_material.get_shader_parameter("selected") if _material.get_shader_parameter("selected") != null else 0.0,
		1.0 if value else 0.0, 0.12)
	set_process(true)

func set_warning(value: bool) -> void:
	if _warning == value:
		return
	_warning = value
	var tween := create_tween()
	tween.tween_method(
		func(v: float) -> void: _material.set_shader_parameter("warning", v),
		1.0 - (1.0 if value else 0.0), 1.0 if value else 0.0, 0.25)
	set_process(true)

## Refuses the move: a quick horizontal rattle.
func shake() -> void:
	var origin := position
	var tween := create_tween()
	for i in 3:
		tween.tween_property(self, "position", origin + Vector2(8, 0), 0.04)
		tween.tween_property(self, "position", origin, 0.04)
	tween.tween_callback(func() -> void: position = origin)

# =============================================================================
# Box bookkeeping — mirrors the board's list so index N here is index N there.
# =============================================================================

func add_box(data: BoxData, at_row: int = -1) -> BoxNode:
	var node := BoxNode.new()
	add_child(node)
	node.setup(data, box_width(), box_height)
	if at_row < 0:
		node.position = slot_position(boxes.size())
		boxes.append(node)
	else:
		node.position = slot_position(at_row)
		boxes.insert(at_row, node)
	return node

func insert_box_below(data: BoxData) -> BoxNode:
	# New rows arrive underneath the stack and shove everything up.
	var node := BoxNode.new()
	add_child(node)
	node.setup(data, box_width(), box_height)
	node.position = slot_position(-1)
	boxes.insert(0, node)
	return node

func take_top_box() -> BoxNode:
	if boxes.is_empty():
		return null
	return boxes.pop_back()

func remove_box_at(row: int) -> BoxNode:
	if row < 0 or row >= boxes.size():
		return null
	return boxes.pop_at(row)

func top_box() -> BoxNode:
	return boxes[-1] if not boxes.is_empty() else null

## Slides every box to the slot its index now implies.
func settle(duration: float = GameConfig.GRAVITY_ANIM) -> float:
	var longest := 0.0
	for i in boxes.size():
		var target := slot_position(i)
		if boxes[i].position.distance_to(target) > 0.5:
			boxes[i].animate_fall_to(target, duration)
			longest = maxf(longest, duration + 0.17)
	return longest

func push_up(duration: float = GameConfig.PUSH_UP_ANIM) -> float:
	var moved := false
	for i in boxes.size():
		var target := slot_position(i)
		if boxes[i].position.distance_to(target) > 0.5:
			boxes[i].animate_push_up(target, duration)
			moved = true
	return duration if moved else 0.0

func clear_boxes() -> void:
	for b in boxes:
		b.queue_free()
	boxes.clear()

# =============================================================================
# Touch — the whole column is the hit target, including empty space above it.
# =============================================================================

func hit_test(local_point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, column_size).has_point(local_point)

func begin_press() -> void:
	pressed.emit(column_index)
	hold_changed.emit(true)

func end_press() -> void:
	hold_changed.emit(false)
