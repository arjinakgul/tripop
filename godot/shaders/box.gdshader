shader_type canvas_item;
render_mode blend_mix;

// One shader draws the whole box: drop shadow, selection glow, diagonal
// gradient fill, glass shine, hairline border and the special-box accent ring.
//
// The Flutter version needed six Paint objects, a MaskFilter blur per box and a
// per-box Path rebuild whenever the size changed. Here it is a single quad with
// no CPU work per frame, which is most of the reason this build stays smooth
// while a full board animates.
//
// The quad is larger than the box by `pad` on every side so the shadow and glow
// have somewhere to fall.

uniform vec4 base_color : source_color = vec4(0.23, 0.51, 0.96, 1.0);
uniform vec2 quad_size = vec2(128.0, 62.0);
uniform float pad = 14.0;
uniform float radius = 10.0;
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 accent : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float accent_amount : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

// Standard source-over compositing on straight-alpha colors.
vec4 over(vec4 dst, vec4 src) {
	float a = src.a + dst.a * (1.0 - src.a);
	vec3 rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(a, 1e-5);
	return vec4(rgb, a);
}

void fragment() {
	vec2 p = UV * quad_size;
	vec2 centre = quad_size * 0.5;
	vec2 half_box = quad_size * 0.5 - vec2(pad);
	vec2 q = p - centre;

	float d = sd_round_box(q, half_box, radius);
	float body = 1.0 - smoothstep(-0.75, 0.75, d);

	vec4 col = vec4(0.0);

	// Drop shadow, offset down like the original's 3px shift.
	float ds = sd_round_box(q - vec2(0.0, 3.0), half_box, radius);
	col = over(col, vec4(0.0, 0.0, 0.0, smoothstep(5.0, -1.0, ds) * 0.30));

	// Selection glow — breathes on `phase`.
	if (glow > 0.001) {
		float pulse = 0.30 + 0.15 * sin(phase);
		col = over(col, vec4(base_color.rgb,
			smoothstep(10.0, -2.0, d) * glow * pulse));
	}

	// Diagonal gradient: highlight -> base -> shade, stops at 0.0 / 0.45 / 1.0.
	vec3 highlight = mix(base_color.rgb, vec3(1.0), 0.35);
	vec3 shade = mix(base_color.rgb, vec3(0.0), 0.30);
	float t = clamp((UV.x + UV.y) * 0.5, 0.0, 1.0);
	vec3 grad = t < 0.45
		? mix(highlight, base_color.rgb, t / 0.45)
		: mix(base_color.rgb, shade, (t - 0.45) / 0.55);
	col = over(col, vec4(grad, body));

	// Glass shine across the top 45% of the box.
	float inner_y = (p.y - pad) / max(quad_size.y - pad * 2.0, 1.0);
	float inset = 1.0 - smoothstep(half_box.x - 4.0, half_box.x - 1.0, abs(q.x));
	float shine = (1.0 - smoothstep(0.0, 0.45, inner_y)) * 0.35 * inset;
	col = over(col, vec4(1.0, 1.0, 1.0, shine * body));

	// Hairline border.
	float edge = 1.0 - smoothstep(0.0, 1.25, abs(d));
	col = over(col, vec4(1.0, 1.0, 1.0, edge * 0.15));

	// Special-box accent ring, pulsing out of phase with the glow.
	if (accent_amount > 0.001) {
		float ring_pulse = 0.40 + 0.20 * sin(phase);
		col = over(col, vec4(accent.rgb, edge * accent_amount * ring_pulse));
	}

	COLOR = vec4(col.rgb, col.a * fade);
}
