class_name BoxData
extends RefCounted
## One box on the board. Plain data — no nodes, no rendering.
## `uid` is a stable identity so the view can follow a box across board mutations.

static var _next_uid := 0

var uid: int
var color_id: int
var special: int  ## GameConfig.SpecialType

func _init(p_color_id: int, p_special: int = GameConfig.SpecialType.NONE) -> void:
	_next_uid += 1
	uid = _next_uid
	color_id = p_color_id
	special = p_special

func color() -> Color:
	return GameConfig.BOX_COLORS[color_id]

func is_special() -> bool:
	return special != GameConfig.SpecialType.NONE

static func reset_uid_counter() -> void:
	_next_uid = 0
