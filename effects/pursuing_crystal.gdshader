shader_type canvas_item;
uniform vec2 heading;
uniform float strength=1.;
uniform float travel;
uniform bool trail=false;
varying vec4 tint;
varying float cell;
void vertex(){
	float cycle=fract(travel/32.);
	float s=trail?(.22+.43*strength):((.35+.65*strength)*(.80+.18*sin(3.14159*cycle)));
	vec2 right=vec2((heading.x<0.?-1.:1.)*(.75+.25*abs(heading.x)),0.);
	vec2 down=vec2(-.55*heading.x,.83-.26*heading.y);
	VERTEX=(right*VERTEX.x+down*VERTEX.y)*s;
	tint=trail?vec4(.68,.88,1.,.20+.62*strength):vec4(.92,1.,1.,.48+.52*strength);
	cell=trail?8.:min(10.,floor(cycle*11.));
}
void fragment(){
	vec2 stride=vec2(80.,83.)*TEXTURE_PIXEL_SIZE;
	COLOR=texture(TEXTURE,UV+vec2(mod(cell,8.),floor(cell/8.))*stride)*tint;
}
