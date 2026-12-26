shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform bool dither_enabled = true;
uniform float color_steps : hint_range(8.0, 32.0) = 20.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.42;
uniform float pixel_scale : hint_range(1.0, 4.0) = 1.5;

uniform bool vhs_enabled = true;
uniform float vhs_strength : hint_range(0.0, 0.5) = 0.14;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.28;

float bayer4(vec2 frag_xy) {
	vec2 p = mod(floor(frag_xy), 4.0);
	int idx = int(p.x) + int(p.y) * 4;
	float v = 0.0;
	if (idx == 0) v = 0.0; else if (idx == 1) v = 8.0; else if (idx == 2) v = 2.0; else if (idx == 3) v = 10.0;
	else if (idx == 4) v = 12.0; else if (idx == 5) v = 4.0; else if (idx == 6) v = 14.0; else if (idx == 7) v = 6.0;
	else if (idx == 8) v = 3.0; else if (idx == 9) v = 11.0; else if (idx == 10) v = 1.0; else if (idx == 11) v = 9.0;
	else if (idx == 12) v = 15.0; else if (idx == 13) v = 7.0; else if (idx == 14) v = 13.0; else v = 5.0;
	return (v + 0.5) / 16.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;

	if (dither_enabled && pixel_scale > 1.01) {
		vec2 px = vec2(pixel_scale) * SCREEN_PIXEL_SIZE;
		vec2 puv = floor(uv / max(vec2(0.0001), px)) * px;
		col = texture(screen_texture, clamp(puv, vec2(0.0), vec2(1.0))).rgb;
	} else {
		col = texture(screen_texture, uv).rgb;
	}

	if (dither_enabled) {
		float b = bayer4(FRAGCOORD.xy / max(1.0, pixel_scale)) - 0.5;
		vec3 dithered = col + (b * 0.45 / color_steps) * dither_strength;
		col = floor(clamp(dithered, vec3(0.0), vec3(1.0)) * color_steps + 0.5) / color_steps;
	}

	if (vhs_enabled && vhs_strength > 0.001) {
		float scan = smoothstep(0.25, 0.85, fract(uv.y * 240.0));
		float grain = fract(sin(dot(uv * 320.0 + vec2(TIME * 7.0, TIME * 3.0), vec2(12.9898, 78.233))) * 43758.5);
		col += (grain - 0.5) * 0.055 * vhs_strength;
		col *= 1.0 - 0.16 * scan * vhs_strength;
	}

	if (vignette_strength > 0.001) {
		vec2 centered = uv - vec2(0.5);
		float vig = clamp(dot(centered, centered) * 2.2, 0.0, 1.0);
		col *= 1.0 - vig * vignette_strength;
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
