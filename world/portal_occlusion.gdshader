shader_type canvas_item;

uniform vec2 hero_feet;
uniform float elevation;
uniform vec2 threshold;
uniform float side;
uniform vec2 side_depths;
uniform vec2 side_edges;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float along = clamp((side * (world_point.x - threshold.x) - side_edges.x) / (side_edges.y - side_edges.x), 0.0, 1.0);
	float jamb_depth = mix(side_depths.x, side_depths.y, along);
	float door_y = threshold.y + mix(0.0, jamb_depth, abs(side));
	float behind = smoothstep(-2.0, 10.0, door_y - hero_feet.y);
	vec2 center = hero_feet - vec2(0.0, elevation + 59.0);
	float radius = length((world_point - center) / vec2(46.0, 78.0));
	float overlap = 1.0 - smoothstep(0.65, 1.15, radius);
	COLOR.a *= 1.0 - 0.85 * behind * overlap;
}
