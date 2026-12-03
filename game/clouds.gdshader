// Mar de nubes bajo la isla flotante.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.18 + vec2(TIME * 0.02, TIME * 0.01);
	float n = noise(p) * 0.55 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.15;
	float puff = smoothstep(0.38, 0.62, n);
	vec3 c = mix(vec3(1.0, 0.84, 0.72), vec3(1.0, 0.98, 0.95), puff);
	float r = length(wpos.xz) / 40.0;
	ALBEDO = c;
	ALPHA = (0.55 + puff * 0.45) * (1.0 - smoothstep(0.6, 1.0, r));
}
