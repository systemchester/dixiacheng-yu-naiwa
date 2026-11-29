shader_type canvas_item;

// Remap the painted swirl and crescent into the same violet blade palette.
void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float light = max(ink.r, max(ink.g, ink.b));
	vec3 violet = mix(vec3(0.20, 0.05, 0.34), vec3(0.75, 0.39, 1.0), light);
	COLOR = vec4(mix(violet, vec3(0.97, 0.85, 1.0), min(ink.g, ink.b)), ink.a);
}
