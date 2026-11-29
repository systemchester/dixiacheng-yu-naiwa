shader_type canvas_item;

// 纯色剪影：保留纹理 alpha、颜色统一替换为 tint。
// 用于角色金色霸体描边（配合多副本偏移叠加成描边圈）。
uniform vec4 tint : source_color = vec4(0.949, 0.722, 0.271, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float pulse = 0.5 - 0.5 * cos(TIME * TAU / 2.0);
	vec3 bronze = tint.rgb * vec3(0.78, 0.68, 0.54);
	vec3 gold = mix(tint.rgb, vec3(1.0, 0.90, 0.63), 0.65);
	COLOR = vec4(mix(bronze, gold, pulse), tex.a * tint.a);
}
