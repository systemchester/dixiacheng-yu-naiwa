shader_type canvas_item;

uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.74, 0.36, 1.0);
uniform vec4 wake_color : source_color = vec4(1.0, 0.43, 0.17, 1.0);
uniform float alpha_mul = 0.94;
uniform float glow_boost = 1.15;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = max(tex.r, max(tex.g, tex.b));
	vec3 ramp = mix(wake_color.rgb, edge_color.rgb, smoothstep(0.16, 0.56, lum));
	ramp = mix(ramp, core_color.rgb, smoothstep(0.54, 0.86, lum));
	ramp = mix(ramp, vec3(1.0), smoothstep(0.86, 1.0, lum) * 0.7);
	COLOR = vec4(ramp * glow_boost, tex.a * alpha_mul);
}
