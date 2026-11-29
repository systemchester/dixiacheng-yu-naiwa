shader_type canvas_item;
render_mode unshaded;

// Both halves of PixelFX's spin-slash atlas share the same projected orbit.
uniform float turn = 0.0;
uniform float strength = 1.0;
const vec2 CELL = vec2(208.0, 104.0);
const vec2 PIVOT = vec2(104.0, 66.0);

void fragment() {
	vec2 atlas_px = UV / TEXTURE_PIXEL_SIZE;
	float layer = step(4.0 * CELL.y, atlas_px.y);
	vec2 px = floor(mod(atlas_px, CELL)) + 0.5;
	vec2 delta = px - PIVOT;
	vec2 radial = vec2(delta.x / 76.0, (delta.y + 0.12 * delta.x) / 19.0);
	float angle = atan(radial.y, radial.x) / TAU;
	float behind = fract(turn - angle + 0.045);
	float trail = smoothstep(0.0, 0.045, behind) * (1.0 - smoothstep(0.075, 0.31, behind));
	// The middle frames contain the intact arc and the flying metal shavings.
	float frame = 5.0 + floor(3.0 * (0.5 - 0.499 * cos(turn * TAU)));
	vec2 tile = vec2(mod(frame, 5.0), floor(frame / 5.0) + 4.0 * layer);
	vec4 arc = texture(TEXTURE, (tile * CELL + px) * TEXTURE_PIXEL_SIZE);
	float light = max(arc.r, max(arc.g, arc.b));
	vec3 gold = mix(vec3(0.88, 0.39, 0.09), vec3(1.0, 0.92, 0.68), light * light);
	COLOR = vec4(gold, arc.a * trail * strength);
}
