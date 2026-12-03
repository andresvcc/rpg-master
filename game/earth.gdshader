// Laterales de la isla: estratos de tierra por altura, tono cálido.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
varying vec3 wpos;
uniform float y_offset = 0.0;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float y = wpos.y + y_offset + sin(wpos.x * 2.3 + wpos.z * 1.7) * 0.06;
	vec3 grass = vec3(0.74, 0.52, 0.33);
	vec3 top = vec3(0.66, 0.42, 0.26);
	vec3 mid = vec3(0.54, 0.33, 0.22);
	vec3 low = vec3(0.38, 0.24, 0.20);
	vec3 c = mix(low, mid, smoothstep(-1.6, -0.9, y));
	c = mix(c, top, smoothstep(-0.7, -0.35, y));
	c = mix(c, grass, smoothstep(-0.09, -0.03, y));
	float band = step(0.5, fract(y * 4.0 + sin(wpos.x * 3.0) * 0.15));
	c *= 0.94 + band * 0.08;
	ALBEDO = c;
}
