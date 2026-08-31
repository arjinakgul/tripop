class_name UiKit
extends RefCounted
## Shared widget builders so every screen looks like the same app.

## Accent now comes from the active theme; kept as a helper so callers read the
## same way they always did.
static func accent() -> Color:
	return Theming.current.accent

## Makes `c` cover the viewport and keep covering it after a rotation or resize.
## Anchors alone are not enough: a Control whose parent is a CanvasLayer or a
## plain Node never gets a layout pass, and silently stays 0x0.
##
## Attaches a small watcher child rather than connecting a shared static
## callable — Godot compares bound callables by method, ignoring the bound
## argument, so a static handler can only ever be connected once per signal.
static func fill_viewport(c: Control) -> void:
	# No anchor preset: the watcher owns the rect, and setting both makes Godot
	# warn that the explicit size will be overridden.
	if c.has_meta("_ui_kit_fitted"):
		return
	c.set_meta("_ui_kit_fitted", true)
	var fitter := _ViewportFitter.new()
	fitter.target = c
	c.add_child(fitter)

## Keeps one Control matched to the viewport rect.
class _ViewportFitter extends Node:
	var target: Control

	func _ready() -> void:
		get_viewport().size_changed.connect(_fit)
		_fit()

	func _fit() -> void:
		if not is_instance_valid(target) or not target.is_inside_tree():
			return
		target.position = Vector2.ZERO
		target.size = target.get_viewport_rect().size

static func glass_style(radius: int = 24, alpha: float = 0.94) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var panel := Theming.current.panel
	style.bg_color = Color(panel.r, panel.g, panel.b, alpha)
	style.set_corner_radius_all(radius)
	style.border_color = Theming.outline(0.16)
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.30 if Theming.current.is_light else 0.45)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0, 8)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	return style

static func panel(radius: int = 24) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", glass_style(radius))
	return p

static func label(text: String, font_size: int, color: Color,
		spacing: int = 0, bold: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	var font: Font = Theme_.bold() if bold else Theme_.regular()
	if spacing > 0:
		var variation := FontVariation.new()
		variation.base_font = font
		variation.spacing_glyph = spacing
		font = variation
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A chunky, high-contrast button. Deliberately large: the audience for this
## game skews older, and 52px of height is a comfortable target.
static func button(text: String, bg: Color, fg: Color = Color.WHITE) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.focus_mode = Control.FOCUS_NONE

	var variation := FontVariation.new()
	variation.base_font = Theme_.bold()
	variation.spacing_glyph = 2
	b.add_theme_font_override("font", variation)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)

	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		var shade: Color = bg
		if state == "pressed":
			shade = bg.darkened(0.12)
		elif state == "hover":
			shade = bg.lightened(0.06)
		style.bg_color = shade
		style.set_corner_radius_all(14)
		style.content_margin_top = 12
		style.content_margin_bottom = 12
		b.add_theme_stylebox_override(state, style)

	add_press_feedback(b)
	return b

## Squish on press. Cheap, and makes every tap feel acknowledged.
static func add_press_feedback(b: BaseButton) -> void:
	b.button_down.connect(func() -> void:
		Sfx.play("tap", 0.7)
		_scale_to(b, Vector2(0.96, 0.96), 0.07))
	b.button_up.connect(func() -> void:
		_scale_to(b, Vector2.ONE, 0.16, Tween.TRANS_BACK))

static func _scale_to(node: Control, target: Vector2, duration: float,
		trans: int = Tween.TRANS_QUAD) -> void:
	if not is_instance_valid(node):
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween()
	tween.tween_property(node, "scale", target, duration) \
		.set_trans(trans).set_ease(Tween.EASE_OUT)

## Small square icon button (pause, settings).
static func icon_button(kind: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(40, 40)
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Theming.surface(0.14 if state == "pressed" else 0.09)
		style.set_corner_radius_all(10)
		style.border_color = Theming.outline(0.10)
		style.set_border_width_all(1)
		b.add_theme_stylebox_override(state, style)
	var glyph := _IconGlyph.new()
	glyph.kind = kind
	glyph.color = Theming.text(0.55)
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(glyph)
	add_press_feedback(b)
	return b

## The frosted backdrop used behind modal panels.
## Frosted modal backdrop. Pass only the strength; the tint follows the theme,
## because a black scrim over a light scheme looks like a rendering fault.
static func backdrop(strength: float = 0.55) -> Control:
	var scrim := Theming.current.scrim
	var tint := Color(scrim.r, scrim.g, scrim.b, strength)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP

	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	root.add_child(copy)

	var rect := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/blur.gdshader")
	material.set_shader_parameter("radius", 4.0)
	material.set_shader_parameter("tint", tint)
	rect.material = material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rect)
	fill_viewport(root)
	fill_viewport(rect)
	return root

## Pops a modal panel in with an elastic settle.
static func animate_in(panel_node: Control, backdrop_node: Control) -> void:
	backdrop_node.modulate.a = 0.0
	panel_node.scale = Vector2(0.85, 0.85)
	panel_node.modulate.a = 0.0
	await panel_node.get_tree().process_frame
	if not is_instance_valid(panel_node):
		return
	panel_node.pivot_offset = panel_node.size * 0.5
	var tween := panel_node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(backdrop_node, "modulate:a", 1.0, 0.18)
	tween.tween_property(panel_node, "modulate:a", 1.0, 0.2)
	tween.tween_property(panel_node, "scale", Vector2.ONE, 0.45) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# =============================================================================

## Vector glyphs, so no icon font ships with the build.
class _IconGlyph extends Control:
	var kind := "pause"
	var color := Color(1, 1, 1, 0.55)

	func _draw() -> void:
		var c := size * 0.5
		var s: float = minf(size.x, size.y) * 0.22
		match kind:
			"pause":
				var w: float = s * 0.42
				draw_rect(Rect2(c + Vector2(-s * 0.62 - w * 0.5, -s), Vector2(w, s * 2.0)), color)
				draw_rect(Rect2(c + Vector2(s * 0.62 - w * 0.5, -s), Vector2(w, s * 2.0)), color)
			"play":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-s * 0.7, -s), c + Vector2(s, 0.0), c + Vector2(-s * 0.7, s),
				]), color)
			"settings":
				draw_arc(c, s, 0.0, TAU, 28, color, maxf(s * 0.30, 1.5), true)
				for i in 6:
					var a: float = TAU * float(i) / 6.0
					var v := Vector2(cos(a), sin(a))
					draw_line(c + v * s * 1.05, c + v * s * 1.5, color, maxf(s * 0.26, 1.5), true)
			"trophy":
				draw_rect(Rect2(c + Vector2(-s * 0.72, -s), Vector2(s * 1.44, s * 1.15)), color)
				draw_rect(Rect2(c + Vector2(-s * 0.25, s * 0.15), Vector2(s * 0.5, s * 0.55)), color)
				draw_rect(Rect2(c + Vector2(-s * 0.8, s * 0.7), Vector2(s * 1.6, s * 0.34)), color)
			"home":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -s), c + Vector2(s, 0.0), c + Vector2(-s, 0.0),
				]), color)
				draw_rect(Rect2(c + Vector2(-s * 0.66, 0.0), Vector2(s * 1.32, s)), color)
			"replay":
				draw_arc(c, s, PI * 0.35, PI * 2.0, 26, color, maxf(s * 0.3, 1.5), true)
				var tip := c + Vector2(cos(PI * 0.35), sin(PI * 0.35)) * s
				draw_colored_polygon(PackedVector2Array([
					tip + Vector2(-s * 0.45, -s * 0.1),
					tip + Vector2(s * 0.2, -s * 0.5),
					tip + Vector2(s * 0.25, s * 0.35),
				]), color)
