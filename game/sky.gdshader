// Cielo pintado: degradado cálido en el horizonte y azul arriba, con nubes suaves.
shader_type sky;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void sky() {
	float h = EYEDIR.y;
	vec3 top = vec3(0.38, 0.62, 0.90);
	vec3 hor = vec3(1.00, 0.86, 0.66);
	vec3 low = vec3(0.98, 0.78, 0.62);
	vec3 c = mix(hor, top, smoothstep(-0.05, 0.6, h));
	c = mix(low, c, smoothstep(-0.6, -0.05, h));
	vec2 uv = EYEDIR.xz / (abs(EYEDIR.y) + 0.35);
	float cl = noise(uv * 2.0 + TIME * 0.01) * 0.6 + noise(uv * 5.0) * 0.4;
	c = mix(c, vec3(1.0, 0.97, 0.93), smoothstep(0.55, 0.75, cl) * 0.6);
	COLOR = c;
}
