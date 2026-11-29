shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float age = 0.0;

void fragment() {
	// Pixel coordinates measured upwards from the weapon on the floor.
	vec2 p = vec2((UV.x - 0.5) * 176.0, 205.0 - UV.y * 218.0);
	float burst = (1.0 - smoothstep(0.18, 0.95, age));
	float pulse = 0.5 + 0.5 * sin(age * 3.2);
	float height = 63.0 + 131.0 * burst;
	float rise = clamp(p.y / height, 0.0, 1.0);
	float beam = exp(-abs(p.x) / (3.5 + 9.0 * rise)) * (1.0 - smoothstep(0.16, 1.0, rise));
	beam *= smoothstep(-3.0, 4.0, p.y) * (0.24 + 1.7 * burst + 0.13 * pulse);
	float radius = length(vec2(p.x, p.y * 2.7));
	float foot = exp(-radius / 19.0) * (0.24 + burst);
	float ring = exp(-abs(radius - 8.0 - 58.0 * min(age / 0.52, 1.0)) / 2.0)
		* (1.0 - smoothstep(0.12, 0.52, age));
	vec2 s = p - vec2(0.0, 20.0);
	float flare = exp(-abs(s.x) / 1.9 - abs(s.y) / 35.0)
		+ exp(-abs(s.y) / 1.6 - abs(s.x) / 37.0);
	vec3 light = vec3(1.0, 0.48, 0.065) * (beam + foot + ring) + vec3(1.0, 0.91, 0.58) * flare * burst;
	for (int i = 0; i < 8; i++) {
		float k = float(i);
		float t = fract(age * (0.60 + 0.04 * mod(k, 3.0)) + k * 0.38197);
		vec2 star = vec2(sin(k * 4.13 + t * 1.3) * (9.0 + t * 26.0), 8.0 + t * (58.0 + k * 7.0));
		vec2 d = abs(p - star);
		float glint = exp(-d.x * 1.5 - d.y * 0.36) + exp(-d.y * 1.5 - d.x * 0.45);
		light += vec3(1.0, 0.82, 0.40) * glint * sin(t * 3.14159) * (0.47 + burst);
	}
	COLOR = vec4(light, 1.0);
}
