shader_type canvas_item;
global uniform float pixel_fx_time;
uniform float started;
uniform float life;
void vertex(){
	float t=clamp((pixel_fx_time-started)/life,0.,1.);
	VERTEX*=.6+.75*sin(t*3.14159265);
	COLOR.a*=1.-t;
}
