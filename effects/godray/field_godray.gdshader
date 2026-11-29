shader_type canvas_item;
render_mode unshaded;

uniform sampler2D mask_texture : filter_linear, repeat_disable;
uniform sampler2D noise_texture : source_color, filter_linear, repeat_enable;
// Start/end on the background painting, measured in normalized texture coordinates.
uniform vec4 beam_path = vec4(0.7, 0.0, 0.45, 0.85);
uniform float width_to_length = 0.248;
uniform vec4 beam_color : source_color = vec4(1.0, 0.94, 0.72, 0.0);

// GodRay3D.tscn, Tyndall Enhanced preset from Roninterr Environment.
uniform int tyndall_ray_count : hint_range(2, 8) = 5;
uniform float tyndall_separation = 0.8;
uniform float tyndall_spread = 0.5;
uniform float tyndall_motion_speed = 0.7;
uniform float tyndall_motion_amount = 0.006;
uniform float tyndall_turbulence = 0.0;
uniform float tyndall_pulse = 0.41;
uniform float tyndall_haze = 0.0;
uniform float tyndall_seed = 0.0;

#include "res://effects/godray/tyndall_pattern.gdshaderinc"

varying vec4 backdrop_modulate;

void vertex() {
	backdrop_modulate = COLOR;
}

void fragment() {
	vec2 axis = (beam_path.zw - beam_path.xy) / TEXTURE_PIXEL_SIZE;
	vec2 offset = (UV - beam_path.xy) / TEXTURE_PIXEL_SIZE;
	float length_squared = max(dot(axis, axis), 0.001);
	vec2 beam_uv = vec2(0.5 + dot(offset, vec2(axis.y, -axis.x)) / (length_squared * width_to_length),
			dot(offset, axis) / length_squared);
	if (all(greaterThanEqual(beam_uv, vec2(0.0))) && all(lessThanEqual(beam_uv, vec2(1.0)))) {
		float light = texture(mask_texture, beam_uv).r * ot2_tyndall_pattern(beam_uv);
		COLOR.rgb += beam_color.rgb * beam_color.a * light * backdrop_modulate.rgb;
	}
}
