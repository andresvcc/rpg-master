// Agua de los estanques: azul con ondas suaves y brillo en los bordes.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = TIME * 0.4;
	float n = noise(wpos.xz * 2.2 + vec2(t, t * 0.7)) * 0.6 + noise(wpos.xz * 5.0 - vec2(t * 1.3, t)) * 0.4;
	vec3 deep = vec3(0.16, 0.48, 0.72);
	vec3 light = vec3(0.45, 0.78, 0.92);
	vec3 c = mix(deep, light, smoothstep(0.45, 0.85, n));
	vec2 q = abs(UV - vec2(0.5)) * 2.0;
	c = mix(c, vec3(0.85, 0.95, 1.0), smoothstep(0.88, 1.0, max(q.x, q.y)) * 0.35);
	ALBEDO = c;
}
