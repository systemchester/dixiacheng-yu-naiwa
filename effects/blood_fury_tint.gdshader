shader_type canvas_item;

// 血之狂暴红染：给角色精灵加一层轻微偏血的色调。
// strength = 0 时与原图完全一致（mix 不生效），buff 结束即无痕还原。
// 只调主 Sprite；金色霸体描边副本用独立 silhouette 材质，不受影响。
uniform float strength : hint_range(0.0, 1.0) = 0.0;

uniform bool plain_steel = false;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (plain_steel) c.rgb = vec3(dot(c.rgb,vec3(.30,.59,.11))) * vec3(1.08,1.03,.98);
	vec3 blood = vec3(c.r * 1.22 + 0.06, c.g * 0.72, c.b * 0.72);
	COLOR = vec4(mix(c.rgb, blood, strength), c.a);
}
