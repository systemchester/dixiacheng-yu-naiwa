shader_type canvas_item;
render_mode unshaded;
uniform sampler2D sheet : source_color,filter_nearest,repeat_disable;
global uniform float pixel_fx_time;
uniform float started;
uniform float impact_time;
uniform vec2 radius;
const vec2 CELL = vec2(272.,232.);
const vec2 ANCHOR = vec2(150.,208.);
const vec2 ZOOM = vec2(2.3,1.88);
// Leading edge in each painted descent frame. Register neighbouring frames
// to their interpolated tip before blending so one moving stone stays solid.
const vec2 TIP[8] = vec2[8](vec2(44,71),vec2(57,87),vec2(71,106),vec2(88,127),vec2(107,151),vec2(128,178),vec2(150,208),vec2(150,208));
vec4 sample_cell(int i,vec2 p){
	if(any(lessThan(p,vec2(0))) || any(greaterThanEqual(p,CELL))) return vec4(0);
	vec2 cell = vec2(float(i%8),float(i/8));
	return texture(sheet,(cell*CELL+floor(p)+0.5)/vec2(textureSize(sheet,0)));
}
vec4 over(vec4 top,vec4 bottom){
	float a = top.a+(1.-top.a)*bottom.a;
	return vec4((top.rgb*top.a+bottom.rgb*bottom.a*(1.-top.a))/max(a,.0001),a);
}
void fragment(){
	float age=max(0.,pixel_fx_time-started);
	vec2 p = floor(UV*vec2(720,510))-vec2(360,420);
	float r = length(p/radius);
	float fall_start = impact_time-.66;
	vec4 result = vec4(0);
	if(age<impact_time){
		float progress = clamp(age/impact_time,0.,1.);
		float border = 1.-smoothstep(.009,.026,abs(r-1.));
		float inner = (1.-smoothstep(.006,.022,abs(r-progress)))*.7;
		float mask = 1.-smoothstep(.98,1.,r);
		result=vec4(mix(vec3(.72,.17,.05),vec3(1.,.75,.28),max(inner,border)),mask*.14+max(inner,border)*.80);
	}
	if(age>=fall_start){
		float frame = age < impact_time ? 6.*clamp((age-fall_start)/.66,0.,1.) : 6.+(age-impact_time)*18.;
		if(frame<30.){
			int i=int(floor(frame)), j=min(i+1,29);
			float t=fract(frame);
			vec2 q=p/ZOOM+ANCHOR;
			vec2 shift=vec2(0);
			if(i<6){shift=mix(TIP[i],TIP[j],t);}
			vec4 a=sample_cell(i,q+(i<6?TIP[i]-shift:vec2(0)));
			vec4 b=sample_cell(j,q+(i<6?TIP[j]-shift:vec2(0)));
			float al=mix(a.a,b.a,t);
			vec3 rgb=mix(a.rgb*a.a,b.rgb*b.a,t)/max(al,.0001);
			result=over(vec4(rgb,al*(1.-smoothstep(27.,30.,frame))),result);
			// The fractured core follows the same registered point as the painted tail.
			if(frame<7.6){
				vec2 head=(mix(TIP[i],TIP[min(i+1,7)],t)-ANCHOR)*ZOOM;
				float progress=clamp(frame/6.,0.,1.);
				vec2 core=(floor((p-head)/2.)*2.+vec2(8.,10.))/mix(18.,44.,progress);
				float angle=atan(core.y,core.x)+frame*.30;
				float shell=1.+.08*sin(5.*angle)+.055*cos(7.*angle+.7);
				float rcore=length(core)/shell;
				float edge=1.-smoothstep(.97,1.04,rcore);
				vec2 spin=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*vec2(length(core),0.);
				float vein=abs(sin(spin.x*6.+1.8*sin(spin.y*3.5))+.55*sin(spin.y*8.));
				float lava=max(1.-smoothstep(.04,.19,vein),smoothstep(.77,.95,rcore));
				vec3 basalt=mix(vec3(.18,.062,.05),vec3(.53,.19,.075),clamp(.51-.42*core.x-.35*core.y+.11*sin(3.*angle),0.,1.));
				vec3 rock=mix(basalt,mix(vec3(.99,.25,.032),vec3(1.,.88,.32),smoothstep(.79,1.,rcore)),lava);
				result=over(vec4(rock,edge*(1.-smoothstep(6.,7.6,frame))*smoothstep(0.,.45,frame)),result);
			}
			float blast=(age-impact_time)/.42;
			if(blast>=0. && blast<1.){
				float edge=1.-pow(1.-blast,2.);
				float ring=(1.-smoothstep(.009,.055,abs(r-edge)))*(1.-blast);
				result=over(vec4(1.,.70,.23,ring),result);
			}
		}
	}
	COLOR=result;
}
