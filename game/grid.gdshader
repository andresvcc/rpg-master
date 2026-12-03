// Rejilla suave sobre el terreno: solo dibuja el borde de cada casilla.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float strength = 0.22;
void fragment() {
	vec2 q = abs(UV - vec2(0.5)) * 2.0;
	float box = max(q.x, q.y);
	float edge = smoothstep(0.90, 0.985, box);
	ALBEDO = vec3(0.10, 0.16, 0.05);
	ALPHA = edge * strength;
}
