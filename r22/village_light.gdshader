shader_type canvas_item;
// 亮度遮罩只調整現成插畫的燈火和水面，不繪製地形或物件。
uniform float phase = 0.0;
uniform bool unlocked = false;
void fragment() {
	vec2 p=UV*vec2(1672.,941.);
	vec3 base=texture(TEXTURE,UV).rgb;
	float portal=(1.-smoothstep(0.80,1.0,length((p-vec2(835.,127.))/vec2(59.,41.))))*smoothstep(.05,.22,base.b-base.r);
	float water=(1.-smoothstep(.8,1.,length((p-vec2(835.,405.))/vec2(147.,76.))))*smoothstep(.07,.27,base.b-base.r);
	float gold=smoothstep(.15,.65,base.r-base.b);
	float lamps=smoothstep(.58,.94,base.r)*gold;
	float market=smoothstep(500.,690.,p.y);
	float light=phase<0.5 ? .68-.5*market : (phase<1.5 ? .87 : 1.);
	float top=1.-smoothstep(74.,104.,p.y);
	if(phase<1.5) light*=1.-.85*top;
	base*=mix(vec3(.89,.92,1.0),vec3(1.),phase*.5);
	base*=1.-gold*(1.-light);
	base+=base*lamps*(.071*sin(TIME*3.2+p.x*.17)+.043*sin(TIME*7.4+p.y))*light;
	base+=base*water*(.10*sin(p.y*.42+TIME*3.)+.09*sin(p.x*.15-p.y*.2+TIME*4.));
	base*=1.-portal*(unlocked ? -.11*sin(TIME*2.3) : .93);
	COLOR=vec4(base,1.);
}
