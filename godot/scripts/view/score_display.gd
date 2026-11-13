class_name ScoreDisplay
extends Control
## Score on the left, personal best on the right. The number counts up to its
## target rather than snapping, and bumps when it changes.

var high_score := 0 : set = _set_high_score

var _score := 0
var _displayed := 0
var _tick := 0.0

var _score_label: Label
var _score_caption: Label
var _best_label: Label
var _best_caption: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_score_caption = _make(9, Theming.text(0.45), HORIZONTAL_ALIGNMENT_LEFT, 3)
	_score_caption.text = L.t("score")

	_score_label = _make(28, Theming.text(1.0), HORIZONTAL_ALIGNMENT_LEFT)
	_score_label.add_theme_constant_override("outline_size", 6)
	# The outline exists to lift the number off the board; on a light scheme it
	# has to be light, or the score gains a black halo.
	_score_label.add_theme_color_override("font_outline_color",
		Color(1, 1, 1, 0.65) if Theming.current.is_light else Color(0, 0, 0, 0.45))

	_best_caption = _make(9, Theming.text(0.35), HORIZONTAL_ALIGNMENT_RIGHT, 2)
	_best_caption.text = L.t("best")

	_best_label = _make(14, Theming.text(0.55), HORIZONTAL_ALIGNMENT_RIGHT)

	resized.connect(_layout)
	_layout()
	_refresh()

## Laid out by hand rather than with anchors: this node is positioned and sized
## explicitly by the game's layout pass, and mixing the two fights Godot.
func _layout() -> void:
	for label in [_score_caption, _score_label, _best_caption, _best_label]:
		if label != null:
			label.size = Vector2(size.x, 0)
	if _score_caption != null:
		_score_caption.position = Vector2(0, -2)
		_score_label.position = Vector2(0, 8)
		_best_caption.position = Vector2(0, -2)
		_best_label.position = Vector2(0, 12)

func _make(font_size: int, color: Color, align: int, spacing: int = 0) -> Label:
	var label := Label.new()
	var font: Font = Theme_.bold()
	if spacing > 0:
		var variation := FontVariation.new()
		variation.base_font = Theme_.bold()
		variation.spacing_glyph = spacing
		font = variation
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func set_score(value: int) -> void:
	# The count-up only ever climbs; a reset snaps straight back down.
	if value < _displayed:
		_displayed = value
	_score = value
	set_process(true)

func reset(value: int = 0) -> void:
	_score = value
	_displayed = value
	_refresh()

func _set_high_score(value: int) -> void:
	high_score = value
	_refresh()

func _process(delta: float) -> void:
	if _displayed >= _score:
		set_process(false)
		return
	_tick += delta
	if _tick <= 0.02:
		return
	_tick = 0.0
	var diff: int = _score - _displayed
	_displayed += clampi(int(ceil(float(diff) * 0.2)), 1, diff)
	_refresh()

func _refresh() -> void:
	if _score_label == null:
		return
	_score_label.text = str(_displayed)
	_best_label.text = str(high_score)

## Quick punch when points land.
func bump() -> void:
	pivot_offset = Vector2(0.0, size.y * 0.5)
	scale = Vector2.ONE
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
