shader_type canvas_item;
// 以既有刻紋銅框的透明通道與明暗上色。邊線、缺口與內圈皆來自原畫。
varying vec4 tone;
void vertex() {
	tone = COLOR;
}
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float relief = dot(art.rgb, vec3(.26, .61, .13));
	vec3 pigment = mix(tone.rgb * .76, tone.rgb * 1.25, smoothstep(.03, .28, relief));
	pigment = mix(pigment, vec3(1.), .63 * smoothstep(.32, .92, relief));
	COLOR = vec4(pigment, art.a * tone.a);
}
