shader_type canvas_item;
global uniform float pixel_fx_time;
uniform float started;
uniform float life;
uniform vec2 radius;
uniform vec4 ink : source_color;
void fragment(){
	float t=clamp((pixel_fx_time-started)/life,0.,1.);
	vec2 p=(UV-.5)*2.*(radius+vec2(12.,30.));
	float k=1.-(1.-t)*(1.-t);
	vec2 q=p*vec2(1.,radius.x/radius.y);
	float arc=abs(length(q)-mix(5.,radius.x,k));
	float a=(1.-smoothstep(.7,1.6,arc))*step(mod(atan(q.y,q.x)+6.283185,6.283185/7.),.70);
	for(int i=0;i<10;i++){
		float fi=float(i);
		vec2 ray=vec2(cos(fi*2.4),sin(fi*2.4));
		vec2 start=ray*radius*k*(.60+.17*float(i%3))-vec2(0.,(14.+float(i%4)*4.)*sin(t*3.14159));
		vec2 line=vec2(5.*ray.x,-3.);
		vec2 diff=p-start;
		float d=length(diff-line*clamp(dot(diff,line)/dot(line,line),0.,1.));
		a=max(a,1.-smoothstep(.7,1.7,d));
	}
	COLOR=vec4(ink.rgb,a*ink.a*(1.-t));
}
