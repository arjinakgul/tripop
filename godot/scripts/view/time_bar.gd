class_name TimeBar
extends Node2D
## The pressure gauge along the bottom. Green to amber to red, pulsing once it
## is nearly full, and iced over while a Time Freezer is active.

## Nearly double the original 6px. This bar says when the next row lands, which
## is the most important thing on screen, and at 6px hugging the bottom edge it
## was also the least visible — the worst pairing for the players this game has.
const HEIGHT := 11.0
const PADDING := 16.0
const CAP_SEGMENTS := 12

var progress := 0.0 : set = _set_progress
var bar_width := 300.0

var _frozen := false
var _pulse := 0.0
var _shimmer := 0.0

func setup(width: float) -> void:
	bar_width = maxf(width - PADDING * 2.0, 1.0)
	queue_redraw()

func _set_progress(value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	# Redrawing only on a visible change keeps this off the hot path.
	if absf(clamped - progress) < 0.002 and clamped != 0.0 and clamped != 1.0:
		progress = clamped
		return
	progress = clamped
	queue_redraw()

func set_frozen(value: bool) -> void:
	_frozen = value
	if value:
		progress = 0.0
		_shimmer = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	var dirty := false
	if _frozen:
		_shimmer += delta * 6.0
		dirty = true
	if progress > 0.75:
		_pulse += delta * 8.0
		dirty = true
	if dirty:
		queue_redraw()

func _draw() -> void:
	var radius := HEIGHT * 0.5
	var track := Rect2(PADDING, 0.0, bar_width, HEIGHT)
	# A visible empty track, so the remaining time reads as a proportion rather
	# than as a bar floating in the dark.
	var rim := Theming.outline(0.16)
	var well := Theming.surface(0.16 if Theming.current.is_light else 0.10)
	_capsule(track.grow(1.0), rim, rim, radius + 1.0)
	_capsule(track, well, well, radius)

	if _frozen:
		_capsule(track, Color("#74B9FF"), Color("#0984E3"), radius)
		var shimmer: float = 0.20 + 0.15 * sin(_shimmer)
		_capsule(track, Color(1, 1, 1, shimmer), Color(1, 1, 1, shimmer), radius)
		return

	if progress <= 0.0:
		return

	var fill := Rect2(PADDING, 0.0, bar_width * progress, HEIGHT)

	# Pulsing red halo when the row is about to land.
	if progress > 0.75:
		var halo: float = 0.10 + 0.10 * sin(_pulse)
		var glow := Color(1.0, 0.2, 0.2, halo)
		_capsule(fill.grow(2.5), glow, glow, radius + 2.5)

	var pair := _colors_for(progress)
	_capsule(fill, pair[0], pair[1], radius)
	# Top highlight along the upper half.
	var top := Rect2(fill.position, Vector2(fill.size.x, HEIGHT * 0.45))
	_capsule(top, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.22), radius)

func _colors_for(p: float) -> Array:
	if p > 0.75:
		return [Color("#FF6B6B"), Color("#EE5A24")]
	if p > 0.5:
		return [Color("#FFBE76"), Color("#F0932B")]
	return [Color("#7BED9F"), Color("#2ED573")]

## A horizontally gradient-filled capsule, drawn as one vertex-coloured polygon.
## Godot interpolates the vertex colours across the triangles, so this is a true
## gradient with rounded caps in a single draw call.
func _capsule(rect: Rect2, from: Color, to: Color, radius: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var cy: float = rect.position.y + rect.size.y * 0.5
	var left := Vector2(rect.position.x + r, cy)
	var right := Vector2(rect.position.x + rect.size.x - r, cy)

	var points := PackedVector2Array()
	# Right cap, sweeping from the top of the bar down around to the bottom.
	for i in CAP_SEGMENTS + 1:
		var a: float = -PI * 0.5 + PI * float(i) / float(CAP_SEGMENTS)
		points.append(right + Vector2(cos(a), sin(a)) * r)
	# Left cap, continuing the outline back around.
	for i in CAP_SEGMENTS + 1:
		var a: float = PI * 0.5 + PI * float(i) / float(CAP_SEGMENTS)
		points.append(left + Vector2(cos(a), sin(a)) * r)

	var colors := PackedColorArray()
	var span: float = maxf(rect.size.x, 0.001)
	for p in points:
		colors.append(from.lerp(to, clampf((p.x - rect.position.x) / span, 0.0, 1.0)))

	draw_polygon(points, colors)
