uniform vec4 ramp[8];
varying vec4 modulation;
void vertex() {
	modulation = COLOR;
}
void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	float value = max(texel.r,max(texel.g,texel.b));
	float t = value * 7.0;
	int i = int(floor(t));
	vec3 rgb = mix(ramp[i].rgb,ramp[min(i+1,7)].rgb,fract(t));
	COLOR = vec4(rgb * smoothstep(0.0,0.08,value),texel.a)*modulation;
}
