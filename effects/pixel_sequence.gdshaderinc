global uniform float pixel_fx_time;
uniform float started;
uniform float rate;
uniform int count = 1;
uniform bool looping = false;
uniform vec2 cell = vec2(1.0);
uniform vec2 origins[128];
uniform int palette = 0;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	float phase = max(0.0, (pixel_fx_time - started) * rate);
	phase = looping ? mod(phase,float(count)) : min(phase,float(count-1));
	int i = int(floor(phase));
	int j = looping ? (i+1)%count : min(i+1,count-1);
	vec2 px = clamp(floor(mod(UV/TEXTURE_PIXEL_SIZE-origins[0],cell))+0.5,vec2(0.5),cell-0.5);
	vec4 a = texture(TEXTURE,(origins[i]+px)*TEXTURE_PIXEL_SIZE);
	vec4 b = texture(TEXTURE,(origins[j]+px)*TEXTURE_PIXEL_SIZE);
	float blend = smoothstep(0.62,1.0,fract(phase));
	float opacity = mix(a.a,b.a,blend);
	vec3 rgb = mix(a.rgb*a.a,b.rgb*b.a,blend)/max(0.0001,opacity);
	if (palette == 1) {
		vec3 violet = mix(vec3(0.20,0.05,0.34),vec3(0.75,0.39,1.0),max(rgb.r,max(rgb.g,rgb.b)));
		rgb = mix(violet,vec3(0.97,0.85,1.0),min(rgb.g,rgb.b));
	} else if (palette == 2) {
		rgb = mix(vec3(0.25,0.48,0.72),vec3(0.91,0.99,1.0),rgb.r);
	}
	COLOR = vec4(rgb,opacity)*tint;
}
