shader_type canvas_item;
// 沿用草地原圖和場景雲層。保留石階與村門火光，草葉反射月色，薄霧隨風移動。
uniform sampler2D clouds : source_color, filter_linear, repeat_enable;
void fragment() {
	vec4 ground = texture(TEXTURE, UV);
	vec3 base = ground.rgb;
	float value = dot(base, vec3(.24,.63,.13));
	float green = smoothstep(.025,.17,base.g-max(base.r,base.b));
	float lantern = smoothstep(.15,.49,base.r-base.b)*smoothstep(.35,.8,base.r);
	vec3 cool = mix(base,vec3(value),.18+.46*green);
	cool *= mix(vec3(.68,.71,.95),vec3(.40,.52,.73),green);
	vec2 uv = UV*vec2(1.8,1.12);
	float mist = texture(clouds,uv+TIME*vec2(.004,.0007)).b;
	float veil = texture(clouds,uv.yx*.72-TIME*vec2(.001,.002)).g;
	float moon = smoothstep(.16,.75,value)*(1.-green*.62);
	cool += vec3(.042,.083,.142)*moon;
	cool += vec3(.12,.18,.29)*(.22+.78*mist)*(.47+.53*veil)*(1.-.48*value);
	COLOR = vec4(mix(cool,base*vec3(1.03,.94,.86),lantern*.88),ground.a);
}