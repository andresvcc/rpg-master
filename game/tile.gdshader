// Cara superior de una casilla: color por instancia, borde suave y moteado pintado.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

varying vec3 wpos;
varying vec4 inst_col;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inst_col = COLOR;
}

void fragment() {
	vec2 q = abs(UV - vec2(0.5)) * 2.0;
	// rejilla: borde redondeado oscuro + bisel claro hacia dentro
	float box = max(q.x, q.y);
	float edge = smoothstep(0.90, 0.97, box);
	float bevel = smoothstep(0.78, 0.90, box) * (1.0 - edge);
	float n = noise(wpos.xz * 3.1) * 0.6 + noise(wpos.xz * 9.0) * 0.4;
	vec3 c = inst_col.rgb;
	c *= 0.93 + n * 0.12;
	// manchas de hierba más clara
	c = mix(c, c * vec3(1.06, 1.04, 0.98), smoothstep(0.62, 0.75, noise(wpos.xz * 1.7 + 3.0)));
	c = mix(c, c * 1.12, bevel);
	c = mix(c, c * 0.62, edge);
	ALBEDO = c;
}
