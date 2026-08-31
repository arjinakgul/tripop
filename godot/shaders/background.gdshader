shader_type canvas_item;

// Deep navy vertical gradient with slow drifting colour orbs. The Flutter menu
// faked this with five blurred Containers; here it is one full-screen quad, so
// it costs nothing to animate continuously behind the game as well as the menu.

uniform vec4 top_color : source_color = vec4(0.058, 0.058, 0.137, 1.0);
uniform vec4 mid_color : source_color = vec4(0.102, 0.102, 0.243, 1.0);
uniform vec4 orb_a : source_color = vec4(0.23, 0.51, 0.96, 1.0);
uniform vec4 orb_b : source_color = vec4(0.94, 0.27, 0.27, 1.0);
uniform vec4 orb_c : source_color = vec4(0.96, 0.62, 0.04, 1.0);
uniform vec4 orb_d : source_color = vec4(0.55, 0.36, 0.96, 1.0);
uniform float orb_strength : hint_range(0.0, 1.0) = 1.0;
// Light themes need the orbs to darken the ground rather than brighten it,
// otherwise they blow out to white and disappear.
uniform float orb_sign = 1.0;
uniform float aspect = 0.462;

vec3 orb(vec2 uv, vec2 centre, float r, vec3 tint, float t) {
	vec2 d = uv - centre;
	d.y /= max(aspect, 0.001);
	float f = 1.0 - smoothstep(0.0, r, length(d));
	return tint * f * f * (0.55 + 0.45 * sin(t));
}

void fragment() {
	float g = 1.0 - abs(UV.y - 0.5) * 2.0;
	vec3 col = mix(top_color.rgb, mid_color.rgb, g);

	float t = TIME * 0.25;
	vec2 uv = UV;
	vec3 wash = vec3(0.0);
	wash += orb(uv, vec2(0.18 + 0.03 * sin(t * 0.7), 0.22), 0.34, orb_a.rgb, t) * 0.09;
	wash += orb(uv, vec2(0.84 + 0.03 * cos(t * 0.5), 0.42), 0.30, orb_b.rgb, t * 1.3) * 0.07;
	wash += orb(uv, vec2(0.30 + 0.04 * cos(t * 0.4), 0.78), 0.36, orb_c.rgb, t * 0.9) * 0.07;
	wash += orb(uv, vec2(0.72 + 0.02 * sin(t * 0.9), 0.88), 0.26, orb_d.rgb, t * 1.1) * 0.06;
	col += wash * orb_strength * orb_sign;

	COLOR = vec4(col, 1.0);
}
