shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform bool dither_enabled = false;
uniform float color_steps : hint_range(8.0, 64.0) = 24.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.35;
uniform float pixel_scale : hint_range(1.0, 4.0) = 1.0;

uniform bool vhs_enabled = false;
uniform float vhs_strength : hint_range(0.0, 0.5) = 0.0;

uniform bool film_grain_enabled = true;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.042;
uniform float chromatic_aberration : hint_range(0.0, 0.01) = 0.0018;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.18;
uniform float terror_intensity : hint_range(0.0, 1.0) = 0.0;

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

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist2 = dot(centered, centered);

	vec2 sample_uv = uv;
	if (dither_enabled && pixel_scale > 1.01) {
		vec2 px = vec2(pixel_scale) * SCREEN_PIXEL_SIZE;
		sample_uv = clamp(floor(uv / max(vec2(0.0001), px)) * px, vec2(0.0), vec2(1.0));
	}

	float terror_pulse = 0.5 + 0.5 * sin(TIME * (5.2 + terror_intensity * 4.5));
	float ca_amount = chromatic_aberration + terror_intensity * (0.0018 + 0.0014 * terror_pulse);
	vec2 ca_offset = centered * dist2 * (ca_amount * 4.5);

	vec3 col;
	if (ca_amount > 0.00005) {
		float r = texture(screen_texture, clamp(sample_uv + ca_offset, vec2(0.0), vec2(1.0))).r;
		float g = texture(screen_texture, sample_uv).g;
		float b = texture(screen_texture, clamp(sample_uv - ca_offset, vec2(0.0), vec2(1.0))).b;
		col = vec3(r, g, b);
	} else {
		col = texture(screen_texture, sample_uv).rgb;
	}

	if (dither_enabled) {
		float b = bayer4(FRAGCOORD.xy / max(1.0, pixel_scale)) - 0.5;
		vec3 dithered = col + (b * 0.45 / color_steps) * dither_strength;
		col = floor(clamp(dithered, vec3(0.0), vec3(1.0)) * color_steps + 0.5) / color_steps;
	}

	if (vhs_enabled && vhs_strength > 0.001) {
		float scan = smoothstep(0.25, 0.85, fract(uv.y * 240.0));
		col *= 1.0 - 0.16 * scan * vhs_strength;
	}

	if (film_grain_enabled && (grain_strength > 0.001 || terror_intensity > 0.01)) {
		float g = hash12(FRAGCOORD.xy + vec2(fract(TIME * 17.3) * 311.0, fract(TIME * 29.7) * 197.0)) - 0.5;
		float g_amt = grain_strength + terror_intensity * 0.055;
		col += g * g_amt;
	}

	float vig_edge = clamp(dist2 * 2.65, 0.0, 1.0);
	float vig_amt = clamp(vignette_strength + terror_intensity * (0.34 + 0.14 * terror_pulse), 0.0, 0.96);
	col *= 1.0 - vig_edge * vig_amt;

	if (terror_intensity > 0.01) {
		float crimson = vig_edge * terror_intensity * (0.20 + 0.16 * terror_pulse);
		col = mix(col, vec3(col.r * 1.15 + 0.12, col.g * 0.55, col.b * 0.55), clamp(crimson, 0.0, 0.42));
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
