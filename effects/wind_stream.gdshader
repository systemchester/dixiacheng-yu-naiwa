shader_type canvas_item;
global uniform float pixel_fx_time;
uniform float started;
uniform float span;
varying vec4 ink;
varying vec2 leaf_uv;
varying flat float leaf;
void vertex(){
	float age=pixel_fx_time-started;
	float speed=COLOR.r*400.;
	float length_px=COLOR.g*150.;
	float lift=COLOR.b*15.;
	float phase=COLOR.a*6.28318;
	bool near=speed>255.;
	int flags=int(round(UV.y/4.));
	float edge=UV.y-float(flags)*4.;
	bool curl=(flags%2)==1;
	int layer=flags/2;
	float u=UV.x;
	float travel=VERTEX.x+age*speed;
	float beat=travel/78.+phase;
	float strength=smoothstep(-.8,.55,sin(travel/113.+phase));
	leaf=layer==2?1.:0.;
	float back=length_px*(1.-(layer==2?1.:u));
	float a=beat-back/78.;
	vec2 pos=vec2(mod(travel,span)-90.-back,VERTEX.y+sin(a)*lift);
	if(curl) pos+=vec2(30.*sin(a*3.1),11.*cos(a*3.1));
	if(layer==2){
		vec2 q=vec2((u-.5)*(4.+6.*abs(sin(beat*2.))),(edge-.5)*7.);
		float rot=.40*sin(beat*1.7);
		pos+=vec2(5.,3.+2.*sin(beat*2.))+mat2(vec2(cos(rot),sin(rot)),vec2(-sin(rot),cos(rot)))*q;
		leaf_uv=(vec2(24.,47.)+vec2(u,edge)*vec2(13.))/vec2(1792.,504.);
		ink=vec4(.86,.91,.70,.28+.66*strength);
	}else{
		if(layer==1) pos+=vec2(13.,4.);
		pos.y+=(edge-.5)*(near&&layer==0?2.:1.);
		float alpha=(.21+.79*strength)*(near?.90:.64)*u*(1.-smoothstep(.9,1.02,u));
		if(layer==1) alpha*=smoothstep(.45,.7,strength);
		ink=vec4(mix(vec3(.58,.78,.74),vec3(.92,.96,.85),u*u),alpha);
	}
	VERTEX=round(pos);
}
void fragment(){COLOR=leaf>.5?texture(TEXTURE,leaf_uv)*ink:ink;}
