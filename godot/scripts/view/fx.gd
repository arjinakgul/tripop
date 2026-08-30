class_name Fx
extends Node2D
## Particle bursts, shockwave rings and floating score popups.
##
## Everything is pooled and GPU-driven. The Flame original built a fresh
## ParticleSystemComponent per pop and simulated every particle on the CPU in
## Dart — with a full board cascading that is thousands of per-frame updates on
## the UI isolate, which is the most likely source of the reported stutter.

const POOL_SIZE := 14
const RING_POOL_SIZE := 6

var _emitters: Array[GPUParticles2D] = []
var _next := 0
var _rings: Array[Node2D] = []
var _next_ring := 0
var _dot: GradientTexture2D

func _ready() -> void:
	_dot = _make_dot_texture()
	for _i in POOL_SIZE:
		var p := GPUParticles2D.new()
		p.texture = _dot
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 1.0
		p.local_coords = false
		p.process_material = ParticleProcessMaterial.new()
		add_child(p)
		_emitters.append(p)
	for _i in RING_POOL_SIZE:
		var ring := _Ring.new()
		ring.visible = false
		add_child(ring)
		_rings.append(ring)

## A soft round dot, built once in memory rather than shipped as an asset.
func _make_dot_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex

func _take() -> GPUParticles2D:
	var p := _emitters[_next]
	_next = (_next + 1) % POOL_SIZE
	return p

func _burst(at: Vector2, cfg: Dictionary) -> void:
	var p := _take()
	p.position = at
	p.amount = cfg.get("amount", 12)
	p.lifetime = cfg.get("lifetime", 0.6)
	var m: ParticleProcessMaterial = p.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = cfg.get("radius", 4.0)
	m.direction = Vector3(cfg.get("dir", Vector2(0, -1)).x, cfg.get("dir", Vector2(0, -1)).y, 0.0)
	m.spread = cfg.get("spread", 180.0)
	m.initial_velocity_min = cfg.get("speed_min", 80.0)
	m.initial_velocity_max = cfg.get("speed_max", 200.0)
	m.gravity = Vector3(0.0, cfg.get("gravity", 300.0), 0.0)
	m.scale_min = cfg.get("scale_min", 0.10)
	m.scale_max = cfg.get("scale_max", 0.24)
	m.angular_velocity_min = cfg.get("spin", 0.0) * -1.0
	m.angular_velocity_max = cfg.get("spin", 0.0)
	m.damping_min = cfg.get("damping", 0.0)
	m.damping_max = cfg.get("damping", 0.0)

	var ramp := Gradient.new()
	var tint: Color = cfg.get("color", Color.WHITE)
	var tint2: Color = cfg.get("color2", tint.lerp(Color.WHITE, 0.5))
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([
		tint2, tint, Color(tint.r, tint.g, tint.b, 0.0),
	])
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	m.color_ramp = ramp_tex

	# Shrinking over life reads as "fizzling out" rather than "vanishing".
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, cfg.get("end_scale", 0.0)))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	m.scale_curve = curve_tex

	p.restart()
	p.emitting = true

## Ordinary match pop, tinted to the box colour.
func pop(at: Vector2, color: Color, box_size: Vector2) -> void:
	_burst(at, {
		"amount": 12, "lifetime": 0.6,
		"radius": box_size.y * 0.3,
		"speed_min": 80.0, "speed_max": 200.0, "gravity": 300.0,
		"scale_min": 0.12, "scale_max": 0.28,
		"color": color, "color2": color.lerp(Color.WHITE, 0.5),
	})

## Signature burst per special type, matching the shapes the original used.
func special(at: Vector2, kind: int, box_size: Vector2) -> void:
	var tint: Color = GameConfig.SPECIAL_COLORS.get(kind, Color.WHITE)
	match kind:
		GameConfig.SpecialType.COLUMN_BOMB:
			# Vertical shockwave — one burst up, one down.
			for dir in [Vector2(0, -1), Vector2(0, 1)]:
				_burst(at, {
					"amount": 18, "lifetime": 1.0, "dir": dir, "spread": 12.0,
					"speed_min": 200.0, "speed_max": 400.0, "gravity": 0.0,
					"scale_min": 0.14, "scale_max": 0.30, "color": tint,
				})
			ring(at, tint, 120.0, 0.45)
		GameConfig.SpecialType.ROW_BOMB:
			for dir in [Vector2(-1, 0), Vector2(1, 0)]:
				_burst(at, {
					"amount": 18, "lifetime": 0.9, "dir": dir, "spread": 14.0,
					"speed_min": 180.0, "speed_max": 400.0, "gravity": 40.0,
					"scale_min": 0.14, "scale_max": 0.28,
					"color": tint, "color2": Color("#FFD700"),
				})
			ring(at, Color("#FFD700"), 130.0, 0.45)
		GameConfig.SpecialType.TIME_FREEZER:
			_burst(at, {
				"amount": 30, "lifetime": 1.5, "spread": 180.0,
				"speed_min": 60.0, "speed_max": 140.0, "gravity": 60.0,
				"scale_min": 0.12, "scale_max": 0.30, "spin": 3.0, "damping": 40.0,
				"color": tint, "color2": Color("#A0D2FF"),
			})
			ring(at, tint, 150.0, 0.7)
		GameConfig.SpecialType.ROW_REMOVER:
			_burst(at, {
				"amount": 28, "lifetime": 1.0, "dir": Vector2(0, -1), "spread": 55.0,
				"speed_min": 150.0, "speed_max": 300.0, "gravity": -30.0,
				"scale_min": 0.14, "scale_max": 0.28,
				"color": tint, "color2": Color("#55EFC4"),
			})
		GameConfig.SpecialType.ROW_ADDER:
			_burst(at, {
				"amount": 24, "lifetime": 0.8, "dir": Vector2(0, 1), "spread": 40.0,
				"speed_min": 150.0, "speed_max": 350.0, "gravity": 500.0,
				"scale_min": 0.14, "scale_max": 0.30,
				"color": tint, "color2": Color("#FF6B81"),
			})
		_:
			pop(at, tint, box_size)

## Expanding ring — used for specials and big chains.
func ring(at: Vector2, color: Color, radius: float, duration: float = 0.45) -> void:
	var r: _Ring = _rings[_next_ring]
	_next_ring = (_next_ring + 1) % RING_POOL_SIZE
	r.play(at, color, radius, duration)

## "+250" style popup that drifts up and fades.
func score_popup(at: Vector2, text: String, color: Color, font: Font, size: int = 20) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	label.position = at
	label.z_index = 10
	add_child(label)
	# Centre it once the font has measured the string.
	await get_tree().process_frame
	if not is_instance_valid(label):
		return
	label.position = at - Vector2(label.size.x * 0.5, label.size.y * 0.5)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 46.0, 0.85) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.85).set_delay(0.25)
	tween.tween_property(label, "scale", Vector2(1.15, 1.15), 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(label.queue_free)

func clear() -> void:
	for p in _emitters:
		p.emitting = false
	for r in _rings:
		r.stop()

# =============================================================================

## A single expanding, fading ring.
class _Ring extends Node2D:
	var _radius := 0.0
	var _width := 4.0
	var _color := Color.WHITE

	func play(at: Vector2, color: Color, target_radius: float, duration: float) -> void:
		position = at
		_color = color
		_radius = target_radius * 0.15
		_width = 5.0
		visible = true
		modulate.a = 1.0
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_method(func(v: float) -> void:
			_radius = v
			queue_redraw(), _radius, target_radius, duration) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		tween.tween_method(func(v: float) -> void:
			_width = v
			queue_redraw(), 5.0, 0.5, duration)
		tween.tween_property(self, "modulate:a", 0.0, duration)
		tween.chain().tween_callback(stop)

	func stop() -> void:
		visible = false

	func _draw() -> void:
		if not visible:
			return
		draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, _color, _width, true)
