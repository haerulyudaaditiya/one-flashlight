shader_type canvas_item;

uniform float glitch_strength : hint_range(0.0, 1.0) = 0.35;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.72;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float frame_t = floor(TIME * 18.0);
	float noise = hash12(uv * vec2(420.0, 260.0) + vec2(frame_t * 13.7, frame_t * 7.3));

	float scan = sin(uv.y * 540.0) * 0.5 + 0.5;
	float bar_pos = fract(TIME * 0.42);
	float tear = smoothstep(0.035, 0.0, abs(uv.y - bar_pos)) * step(0.65, hash12(vec2(frame_t, 2.1)));

	vec2 centered = uv * 2.0 - 1.0;
	float dist_sq = dot(centered, centered);
	float vig = smoothstep(0.35, 1.45, dist_sq) * vignette_strength;

	float static_alpha = (0.06 + noise * 0.14 + tear * 0.25) * glitch_strength;
	float scan_alpha = (1.0 - scan) * 0.08;
	float alpha = clamp(vig * 0.55 + static_alpha + scan_alpha, 0.0, 0.72);

	vec3 col = mix(vec3(0.03, 0.04, 0.05), vec3(0.55, 0.62, 0.58), noise * 0.6 + tear * 0.4);
	COLOR = vec4(col, alpha);
}
