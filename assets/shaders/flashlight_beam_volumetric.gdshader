shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform float beam_alpha : hint_range(0.0, 0.5) = 0.13;
uniform float beam_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float edge_power : hint_range(0.5, 6.0) = 2.4;

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), edge_power);
	float len_fade = smoothstep(0.0, 0.06, UV.y) * pow(max(0.0, 1.0 - UV.y), 1.85);
	float near_cam = smoothstep(0.28, 0.95, length(VERTEX));
	float haze_a = sin(UV.y * 14.0 - TIME * 0.55 + UV.x * 12.56637) * 0.5 + 0.5;
	float haze_b = sin(UV.y * 23.0 + TIME * 0.31 - UV.x * 18.84955) * 0.5 + 0.5;
	float haze = 0.82 + 0.24 * (haze_a * 0.6 + haze_b * 0.4);
	float alpha = fresnel * len_fade * near_cam * haze * beam_alpha * beam_intensity;
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
