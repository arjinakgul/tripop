shader_type canvas_item;
render_mode blend_mix;

// Glassmorphism column: soft vertical wash, hairline border, selection glow and
// the red warning pulse once the stack gets dangerous.

uniform vec2 quad_size = vec2(120.0, 700.0);
uniform float pad = 10.0;
uniform float radius = 16.0;
uniform float selected : hint_range(0.0, 1.0) = 0.0;
uniform float warning : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
uniform vec4 surface_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec4 over(vec4 dst, vec4 src) {
	float a = src.a + dst.a * (1.0 - src.a);
	vec3 rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(a, 1e-5);
	return vec4(rgb, a);
}

void fragment() {
	vec2 p = UV * quad_size;
	vec2 half_box = quad_size * 0.5 - vec2(pad);
	vec2 q = p - quad_size * 0.5;

	float d = sd_round_box(q, half_box, radius);
	float body = 1.0 - smoothstep(-0.75, 0.75, d);
	float edge = 1.0 - smoothstep(0.0, 1.25, abs(d));

	vec4 col = vec4(0.0);

	// Selection glow spills outside the border.
	if (selected > 0.001) {
		col = over(col, vec4(surface_color.rgb, smoothstep(14.0, -2.0, d) * 0.08 * selected));
	}

	// Frosted fill, brighter at the top and brighter again when selected.
	float top = mix(0.06, 0.12, selected);
	float bottom = mix(0.02, 0.06, selected);
	float wash = mix(top, bottom, UV.y);
	col = over(col, vec4(surface_color.rgb, wash * body));

	// Border.
	col = over(col, vec4(outline_color.rgb, edge * mix(0.10, 0.28, selected)));

	// Warning pulse — suppressed while the column is selected, as in the original.
	float warn = warning * (1.0 - selected);
	if (warn > 0.001) {
		float a = (0.15 + 0.15 * sin(phase)) * warn;
		col = over(col, vec4(1.0, 0.32, 0.36, edge * a * 1.6));
		col = over(col, vec4(1.0, 0.0, 0.0, smoothstep(10.0, -2.0, d) * a * 0.35));
	}

	COLOR = col;
}
