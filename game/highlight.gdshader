shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(0.2, 0.5, 1.0, 0.5);
uniform float pulse = 0.0;
void fragment() {
	vec2 q = abs(UV - vec2(0.5)) * 2.0;
	float edge = smoothstep(0.72, 0.95, max(q.x, q.y));
	float a = color.a * (0.75 + 0.25 * edge) * (1.0 + pulse * 0.25 * sin(TIME * 5.0));
	ALBEDO = mix(color.rgb, vec3(1.0), edge * 0.45);
	ALPHA = clamp(a, 0.0, 1.0);
}
