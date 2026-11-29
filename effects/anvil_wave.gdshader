shader_type canvas_item;
global uniform float pixel_fx_time;
uniform float started;
uniform float speed;
void fragment(){
	vec2 p=floor(UV*vec2(62,42))-vec2(42.,29.);
	float age=(pixel_fx_time-started)*speed/10.;
	vec4 c=vec4(0.);
	for(int i=0;i<4;i++){
		vec2 base=vec2(-8.*float(i),-10.+8.*float(i%3));
		vec2 tip=base+vec2(4.,-7.-9.*sin(fract(age+.27*float(i))*3.14159));
		float u=clamp((p.y-tip.y)/(base.y+1.-tip.y),0.,1.);
		float left=mix(tip.x,base.x-10.,u);
		if(p.y>=tip.y && p.y<=base.y+1. && p.x>=left && p.x<=mix(tip.x,base.x+6.,u)){
			c=p.x-left<2.?vec4(1.,.8,.47,1.):vec4(.69,.34,.22,1.);
		}
	}
	vec2 arc=p+vec2(5.,0.);
	if(abs(atan(arc.y,arc.x))<1.477 && abs(length(arc)-13.)<1.2)c=vec4(1.,.87,.54,1.);
	COLOR=c;
}
