// Adapted from PixelFX's arcane/_cutring.gdshader (see art/pixelfx/LICENSE.txt).
shader_type canvas_item;
render_mode unshaded;
global uniform float pixel_fx_time;
uniform float started;
uniform float lifetime = 0.5;
uniform bool inward = false;
uniform float inner_radius = 0.12;

void fragment() {
	float t = clamp((pixel_fx_time - started) / lifetime, 0.0, 1.0);
	vec2 pixel = floor((UV - 0.5) * vec2(128.0, 72.0)) + 0.5;
	float d = length(pixel / vec2(64.0, 36.0));
	float travel = 1.0 - pow(1.0 - t, 1.7);
	float r = mix(inner_radius, 0.97, inward ? 1.0 - travel : travel);
	float width = mix(0.065, 0.022, t);
	float edge = abs(d - r);
	float crest = 1.0 - smoothstep(width * 0.3, width, edge);
	float wake = 1.0 - smoothstep(0.015, 0.044, abs(d - (r + (inward ? 0.10 : -0.10))));
	float halo = 1.0 - smoothstep(width, width + 0.075, edge);
	float alpha = max(crest,max(0.52*wake,0.32*halo));
	vec3 ink = mix(vec3(0.46,0.11,0.85),vec3(0.96,0.78,1.0),crest);
	COLOR = vec4(ink, alpha * smoothstep(0.0,0.08,t) * (1.0-smoothstep(0.62,1.0,t)));
}
