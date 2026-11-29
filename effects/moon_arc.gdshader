shader_type canvas_item;

void fragment() {
	vec4 stroke = texture(TEXTURE, UV);
	vec3 silver = mix(vec3(0.25, 0.48, 0.72), vec3(0.91, 0.99, 1.0), stroke.r * stroke.r);
	COLOR = vec4(silver, stroke.a);
}
