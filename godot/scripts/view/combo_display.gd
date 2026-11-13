class_name ComboDisplay
extends Node2D
## The big "x3 COMBO" flash and the "ALL CLEAR!" banner.

const TIER_COLORS: Array[Color] = [
	Color("#FFD700"),     # x2 fallback
	Color("#FFD700"),     # x2 gold
	Color("#FF6B6B"),     # x3
	Color("#FF3838"),     # x4+
]
const ALL_CLEAR_COLOR := Color("#7BED9F")

var _count_label: Label
var _caption_label: Label
var _bonus_label: Label
var _glow: Node2D
var _glow_color := Color.WHITE
var _glow_radius := 50.0
var _hide_tween: Tween

func _ready() -> void:
	_glow = Node2D.new()
	_glow.draw.connect(_draw_glow)
	add_child(_glow)

	_count_label = _make(52, 2.0)
	_caption_label = _make(18, 4.0)
	_bonus_label = _make(20, 0.0)
	modulate.a = 0.0
	visible = false

func _make(font_size: int, spacing: float) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Theme_.bold())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color",
		Color(1, 1, 1, 0.75) if Theming.current.is_light else Color(0, 0, 0, 0.5))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if spacing > 0.0:
		# Godot has no letter-spacing constant, so widen via the font's extra spacing.
		var variation := FontVariation.new()
		variation.base_font = Theme_.bold()
		variation.spacing_glyph = int(spacing)
		label.add_theme_font_override("font", variation)
	add_child(label)
	return label

## Soft radial falloff. Stacked flat circles read as a muddy disc behind the
## text rather than as light.
func _draw_glow() -> void:
	var r := _glow_radius * 2.2
	_glow.draw_texture_rect(_glow_texture(), Rect2(-Vector2(r, r), Vector2(r, r) * 2.0),
		false, Color(_glow_color.r, _glow_color.g, _glow_color.b, 0.55))

static var _glow_tex: GradientTexture2D

static func _glow_texture() -> GradientTexture2D:
	if _glow_tex == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gradient.colors = PackedColorArray([
			Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.0),
		])
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = gradient
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 128
		_glow_tex.height = 128
	return _glow_tex

func show_combo(count: int, bonus: int) -> void:
	var tier: int = clampi(count - 2, 0, TIER_COLORS.size() - 1)
	var color := TIER_COLORS[tier]
	_glow_color = color
	_glow_radius = 50.0

	_style(_count_label, "x%d" % count, color)
	_style(_caption_label, L.t("combo"), Color(color.r, color.g, color.b, 0.85))
	_style(_bonus_label, "+%d" % bonus if bonus > 0 else "", Theming.text(0.8))
	_layout()
	_play(0.4)

func show_all_clear(bonus: int) -> void:
	_glow_color = ALL_CLEAR_COLOR
	_glow_radius = 62.0

	_style(_count_label, L.t("all_clear"), ALL_CLEAR_COLOR)
	_count_label.add_theme_font_size_override("font_size", 34)
	_style(_caption_label, "", ALL_CLEAR_COLOR)
	_style(_bonus_label, "+%d" % bonus, Theming.text(0.8))
	_layout()
	_play(0.5)

func _style(label: Label, text: String, color: Color) -> void:
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.visible = text != ""

func _layout() -> void:
	# Stack the three lines and centre the block on this node's origin.
	var width := 320.0
	var lines: Array[Label] = []
	for label in [_count_label, _caption_label, _bonus_label]:
		if label.visible:
			lines.append(label)
	var total := 0.0
	for label in lines:
		label.size = Vector2(width, 0)
		label.reset_size()
		label.size.x = width
		total += label.get_minimum_size().y
	var y := -total * 0.5
	for label in lines:
		var h := label.get_minimum_size().y
		label.position = Vector2(-width * 0.5, y)
		y += h
	_glow.queue_redraw()

func _play(pop_duration: float) -> void:
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	visible = true
	modulate.a = 1.0
	scale = Vector2(0.3, 0.3)
	_count_label.add_theme_font_size_override("font_size",
		34 if _count_label.text == L.t("all_clear") else 52)

	_hide_tween = create_tween()
	_hide_tween.tween_property(self, "scale", Vector2.ONE, pop_duration) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_hide_tween.tween_interval(1.2)
	_hide_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_hide_tween.tween_callback(func() -> void: visible = false)

func hide_now() -> void:
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	modulate.a = 0.0
	visible = false
