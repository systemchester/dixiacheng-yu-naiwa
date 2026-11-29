shader_type canvas_item;
uniform float travel;
uniform float facing;
void fragment(){
	vec2 p=floor(UV*vec2(160,110));
	float x=facing>0.?158.-p.x:p.x;
	float a=0.;
	for(int i=0;i<4;i++){
		float b=float(i);
		float u=(x-11.)/max(.1,min(travel,123.)*(.8+.13*sin(b*2.)));
		float y=88.-b*21.+sin(u*4.8+b+travel/47.)*(2.+u*5.);
		if(u>=0. && u<1. && abs(p.y-y)<(i%2==0?1.2:.75)) a=max(a,.86*(1.-u));
	}
	COLOR=vec4(.79,1.,.93,a);
}
