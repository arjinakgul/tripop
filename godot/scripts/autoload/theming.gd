extends Node
## Holds the active theme and tells the screens when it changes.

signal changed()

var current: GameTheme

func _ready() -> void:
	current = GameTheme.by_id(Storage.theme_id)

func set_theme(theme_id: String) -> void:
	if current != null and current.id == theme_id:
		return
	current = GameTheme.by_id(theme_id)
	Storage.set_theme_id(current.id)
	changed.emit()

## Convenience passthroughs, so callers read as `Theming.text(0.4)`.
func text(alpha: float = 1.0) -> Color:
	return current.ink(alpha)

func surface(alpha: float) -> Color:
	return current.surface_at(alpha)

func outline(alpha: float) -> Color:
	return current.outline_at(alpha)

func box_color(color_id: int) -> Color:
	return current.boxes[color_id]

## Applies the whole scheme to a background shader material.
func style_background(material: ShaderMaterial, orb_strength: float, aspect: float) -> void:
	material.set_shader_parameter("top_color", current.bg_top)
	material.set_shader_parameter("mid_color", current.bg_mid)
	material.set_shader_parameter("orb_a", current.orbs[0])
	material.set_shader_parameter("orb_b", current.orbs[1])
	material.set_shader_parameter("orb_c", current.orbs[2])
	material.set_shader_parameter("orb_d", current.orbs[3])
	material.set_shader_parameter("orb_strength", orb_strength)
	# On a light ground the orbs have to subtract, or they blow out to white.
	material.set_shader_parameter("orb_sign", -1.0 if current.is_light else 1.0)
	material.set_shader_parameter("aspect", aspect)
	RenderingServer.set_default_clear_color(current.bg_top)
