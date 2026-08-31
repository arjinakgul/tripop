shader_type canvas_item;

// Frosted backdrop for the pause and game-over panels.
//
// This samples an explicit disc rather than a screen-texture mip level. Mip
// sampling is the usual trick, but the compatibility renderer does not generate
// screen-texture mipmaps, so it silently returns level 0 and blurs nothing —
// which is exactly what happened here. 13 taps always works, on every renderer,
// and these panels only appear while the game is paused.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float radius : hint_range(0.0, 12.0) = 4.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 0.5);

// Two rings of six, plus the centre.
const vec2 TAPS[12] = {
	vec2( 1.0,  0.0), vec2( 0.5,  0.866), vec2(-0.5,  0.866),
	vec2(-1.0,  0.0), vec2(-0.5, -0.866), vec2( 0.5, -0.866),
	vec2( 1.6,  0.9), vec2( 0.0,  1.85), vec2(-1.6,  0.9),
	vec2(-1.6, -0.9), vec2( 0.0, -1.85), vec2( 1.6, -0.9)
};

void fragment() {
	vec2 step_size = SCREEN_PIXEL_SIZE * radius;
	vec3 sum = texture(screen_tex, SCREEN_UV).rgb * 1.5;
	float weight = 1.5;
	for (int i = 0; i < 12; i++) {
		// Inner ring counts for more than the outer one.
		float w = i < 6 ? 1.0 : 0.6;
		sum += texture(screen_tex, SCREEN_UV + TAPS[i] * step_size).rgb * w;
		weight += w;
	}
	vec3 blurred = sum / weight;
	COLOR = vec4(mix(blurred, tint.rgb, tint.a), 1.0);
}
