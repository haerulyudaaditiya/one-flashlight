shader_type spatial;
render_mode unshaded;

uniform sampler2D screen_tex : source_color, filter_linear;
uniform vec3 tint_color : source_color = vec3(0.45, 0.95, 0.58);
uniform float scanline_strength : hint_range(0.0, 0.6) = 0.22;
uniform float noise_strength : hint_range(0.0, 0.3) = 0.07;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec3 raw = texture(screen_tex, uv).rgb;
	float luma = dot(raw, vec3(0.299, 0.587, 0.114));
	// Boost low-light security camera gain so dark corridors stay readable on CRT
	float boosted = clamp(pow(max(luma, 0.0) * 2.1, 0.85), 0.02, 1.0);
	vec3 col = mix(raw * 1.4, vec3(boosted) * tint_color, 0.68);

	float scan = sin(uv.y * 240.0 * 3.14159265) * 0.5 + 0.5;
	col *= mix(1.0 - scanline_strength, 1.0, scan);

	float grain = hash12(uv * vec2(320.0, 240.0) + vec2(floor(TIME * 15.0) * 17.3, floor(TIME * 15.0) * 9.1));
	col += (grain - 0.5) * noise_strength;

	vec2 edge = uv * 2.0 - 1.0;
	float vig = 1.0 - smoothstep(0.65, 1.38, dot(edge, edge));
	col *= mix(0.32, 1.0, vig);

	ALBEDO = clamp(col, 0.0, 1.4);
}
