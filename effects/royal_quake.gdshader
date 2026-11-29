shader_type canvas_item;
render_mode unshaded;
global uniform float pixel_fx_time;
uniform float started;
uniform vec2 floor_size;
uniform vec2 impact;

void fragment() {
	vec2 px = floor(UV * floor_size * 0.5)*2.0;
	float t = clamp((pixel_fx_time-started)/0.48,0.0,1.0);
	float dx = abs(px.x-impact.x);
	float front = (1.0-pow(1.0-t,3.0))*floor_size.x;
	float scars = 0.0;
	for (int k=0; k<3; k++) {
		float n = float(k);
		float depth = (n-1.0)*min(43.0,dx*0.23);
		float crack = impact.y + depth + sin(px.x*.045+n)*7.0 + abs(fract(px.x*.019+n*.36)-.5)*17.0;
		scars = max(scars, 1.0-smoothstep(1.0,3.0,abs(px.y-crack)));
	}
	float flash = exp(-t*15.0)*0.14;
	float ember = scars*smoothstep(-16.0,6.0,front-dx)*(1.0-t);
	float dust = (1.0-smoothstep(0.0,14.0,abs(dx-front)))*(1.0-t)*0.22;
	COLOR = vec4(mix(vec3(.68,.43,.25),vec3(1.0,.83,.54),ember),max(flash+dust,ember*.85));
}
