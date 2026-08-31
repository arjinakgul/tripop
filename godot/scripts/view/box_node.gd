class_name BoxNode
extends Node2D
## One box on screen. Position is the box's top-left corner, matching the Dart
## component so the ported layout maths carries over unchanged.

const PAD := 14.0          ## quad margin so shadow and glow have room
const GAP := 4.0           ## vertical gap between stacked boxes
const RADIUS := 10.0

static var _shader: Shader = preload("res://shaders/box.gdshader")

var data: BoxData
var box_size := Vector2(100.0, 34.0)

var _body: ColorRect
var _icon: Node2D
var _material: ShaderMaterial
var _phase := 0.0
var _glow := 0.0

func setup(p_data: BoxData, width: float, height: float) -> void:
	data = p_data
	box_size = Vector2(width, height)

	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("base_color", data.color())
	_material.set_shader_parameter("quad_size", box_size + Vector2(PAD, PAD) * 2.0)
	_material.set_shader_parameter("pad", PAD)
	_material.set_shader_parameter("radius", RADIUS)
	_material.set_shader_parameter("fade", 1.0)
	if data.is_special():
		_material.set_shader_parameter("accent", GameConfig.SPECIAL_COLORS[data.special])
		_material.set_shader_parameter("accent_amount", 1.0)

	_body = ColorRect.new()
	_body.material = _material
	_body.size = box_size + Vector2(PAD, PAD) * 2.0
	_body.position = Vector2(-PAD, -PAD)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	# One overlay layer carries both the colourblind shape and the special icon.
	if data.is_special() or Storage.colorblind_shapes:
		_icon = Node2D.new()
		_icon.draw.connect(_draw_icon)
		add_child(_icon)
		_icon.queue_redraw()

	# Scale and fade pivot on the box centre, not its corner.
	_body.pivot_offset = _body.size * 0.5

	# Randomise the starting phase so a full board does not pulse in lockstep.
	_phase = randf() * TAU

func _process(delta: float) -> void:
	# Only boxes that actually animate something need per-frame work.
	if _glow <= 0.001 and (data == null or not data.is_special()):
		set_process(false)
		return
	_phase += delta * 2.5
	_material.set_shader_parameter("phase", _phase)

func set_glowing(value: bool) -> void:
	_glow = 1.0 if value else 0.0
	_material.set_shader_parameter("glow", _glow)
	if value:
		set_process(true)

## The box's centre in its parent's space — where particles should spawn.
func centre() -> Vector2:
	return position + box_size * 0.5

# =============================================================================
# Special-box icons, drawn as vectors so no icon font has to ship.
# =============================================================================

func _draw_icon() -> void:
	if Storage.colorblind_shapes:
		_draw_color_shape()
	if data.is_special():
		_draw_special_icon()

## A shape per colour, drawn on the left so it never collides with a special
## box's centred icon. Small and low-contrast: it should be findable when you
## need it and ignorable when you do not.
func _draw_color_shape() -> void:
	var r: float = box_size.y * 0.21
	var c := Vector2(maxf(box_size.x * 0.14, r + 6.0), box_size.y * 0.5)
	var ink := Color(1, 1, 1, 0.72)
	var width: float = maxf(r * 0.34, 1.4)

	match GameConfig.BOX_SHAPES[data.color_id]:
		GameConfig.BoxShape.CIRCLE:
			_icon.draw_arc(c, r, 0.0, TAU, 24, ink, width, true)
		GameConfig.BoxShape.TRIANGLE:
			_outline([
				c + Vector2(0, -r), c + Vector2(r * 0.92, r * 0.72),
				c + Vector2(-r * 0.92, r * 0.72),
			], ink, width)
		GameConfig.BoxShape.SQUARE:
			var h: float = r * 0.82
			_outline([
				c + Vector2(-h, -h), c + Vector2(h, -h),
				c + Vector2(h, h), c + Vector2(-h, h),
			], ink, width)
		GameConfig.BoxShape.DIAMOND:
			_outline([
				c + Vector2(0, -r), c + Vector2(r * 0.82, 0),
				c + Vector2(0, r), c + Vector2(-r * 0.82, 0),
			], ink, width)
		GameConfig.BoxShape.STAR:
			var points: Array[Vector2] = []
			for i in 10:
				var angle: float = -PI * 0.5 + TAU * float(i) / 10.0
				var radius: float = r if i % 2 == 0 else r * 0.46
				points.append(c + Vector2(cos(angle), sin(angle)) * radius)
			_outline(points, ink, width)

func _outline(points: Array, color: Color, width: float) -> void:
	for i in points.size():
		_icon.draw_line(points[i], points[(i + 1) % points.size()], color, width, true)

func _draw_special_icon() -> void:
	var c := box_size * 0.5
	var r: float = box_size.y * 0.38
	var white := Color(1, 1, 1, 0.95)

	_icon.draw_circle(c, r, Color(0, 0, 0, 0.7))
	_icon.draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 1.5, true)

	var s: float = r * 0.62          # icon half-extent
	var w: float = maxf(r * 0.16, 1.6)  # stroke width
	match data.special:
		GameConfig.SpecialType.COLUMN_BOMB:
			_arrow(c + Vector2(0, -s), Vector2(0, -1), s * 0.8, w, white)
			_arrow(c + Vector2(0, s), Vector2(0, 1), s * 0.8, w, white)
		GameConfig.SpecialType.ROW_BOMB:
			_arrow(c + Vector2(-s, 0), Vector2(-1, 0), s * 0.8, w, white)
			_arrow(c + Vector2(s, 0), Vector2(1, 0), s * 0.8, w, white)
		GameConfig.SpecialType.TIME_FREEZER:
			for i in 3:
				var a: float = PI / 3.0 * float(i)
				var v := Vector2(cos(a), sin(a)) * s
				_icon.draw_line(c - v, c + v, white, w, true)
				# Little barbs, so it reads as a snowflake rather than an asterisk.
				var along := v.normalized()
				var across := v.orthogonal().normalized()
				for dir_sign: float in [-1.0, 1.0]:
					var tip: Vector2 = c + v * dir_sign
					var back: Vector2 = tip - along * dir_sign * s * 0.38
					_icon.draw_line(tip, back + across * s * 0.26, white, w * 0.8, true)
					_icon.draw_line(tip, back - across * s * 0.26, white, w * 0.8, true)
		GameConfig.SpecialType.ROW_REMOVER:
			_icon.draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), white, w * 1.3, true)
		GameConfig.SpecialType.ROW_ADDER:
			_icon.draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), white, w * 1.3, true)
			_icon.draw_line(c + Vector2(0, -s), c + Vector2(0, s), white, w * 1.3, true)

func _arrow(tip: Vector2, dir: Vector2, length: float, width: float, col: Color) -> void:
	var tail := tip - dir * length
	_icon.draw_line(tail, tip, col, width, true)
	var side := dir.orthogonal() * length * 0.42
	_icon.draw_line(tip, tip - dir * length * 0.45 + side, col, width, true)
	_icon.draw_line(tip, tip - dir * length * 0.45 - side, col, width, true)

# =============================================================================
# Animations — Godot Tweens replace Flame's effect stack.
# =============================================================================

## Arcs to `target` (parent-space top-left) like a thrown box.
func animate_move_to(target: Vector2, duration: float = GameConfig.MOVE_ANIM) -> Tween:
	var start := position
	var peak: float = minf(start.y, target.y) - 80.0
	var tween := create_tween()
	tween.set_parallel(true)
	# Horizontal glide and a separate vertical arc gives a quadratic-Bezier feel.
	tween.tween_property(self, "position:x", target.x, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(
		func(t: float) -> void:
			var a: float = lerpf(start.y, peak, t)
			var b: float = lerpf(peak, target.y, t)
			position.y = lerpf(a, b, t),
		0.0, 1.0, duration)
	# A touch of spin sells the throw.
	tween.tween_property(_body, "rotation", 0.0, duration).from(signf(target.x - start.x) * 0.16)
	return tween

func animate_fall_to(target: Vector2, duration: float = GameConfig.GRAVITY_ANIM) -> Tween:
	var tween := create_tween()
	tween.tween_property(self, "position", target, duration) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# Squash on landing — the single cheapest bit of juice in the whole game.
	tween.chain().tween_property(_body, "scale", Vector2(1.14, 0.86), 0.05) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(_body, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return tween

func animate_push_up(target: Vector2, duration: float = GameConfig.PUSH_UP_ANIM) -> Tween:
	var tween := create_tween()
	tween.tween_property(self, "position", target, duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween

## Swells then collapses. Returns the tween so the caller can await it.
func animate_pop() -> Tween:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_body, "scale", Vector2(1.25, 1.25), 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().set_parallel(true)
	tween.tween_property(_body, "scale", Vector2.ZERO, GameConfig.POP_ANIM - 0.08) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_method(
		func(v: float) -> void: _material.set_shader_parameter("fade", v),
		1.0, 0.0, GameConfig.POP_ANIM - 0.08)
	if _icon != null:
		tween.tween_property(_icon, "modulate:a", 0.0, GameConfig.POP_ANIM - 0.08)
	return tween

func animate_select() -> void:
	set_glowing(true)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 10.0, GameConfig.SELECT_ANIM) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "scale", Vector2(1.08, 1.08), GameConfig.SELECT_ANIM) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func animate_deselect(rest_y: float) -> void:
	set_glowing(false)
	_material.set_shader_parameter("glow", 0.0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", rest_y, GameConfig.SELECT_ANIM) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "scale", Vector2.ONE, GameConfig.SELECT_ANIM) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Drops in from above with a slight overshoot — used when a box spawns.
func animate_spawn() -> void:
	_body.scale = Vector2(0.6, 0.6)
	var tween := create_tween()
	tween.tween_property(_body, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
