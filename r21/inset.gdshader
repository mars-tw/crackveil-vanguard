shader_type canvas_item;
// 選取老房間原畫中央的地面，避開四側的牆面。由原石板自然過渡到舊街路面。
varying vec4 tone;
void vertex() {
	tone = COLOR;
}
void fragment() {
	vec4 original = texture(TEXTURE, UV);
	vec2 pos = (UV - vec2(.19, .28)) / .62;
	vec2 edge = min(pos, 1.0 - pos);
	float strength = smoothstep(.012, .27, edge.x) * smoothstep(.012, .26, edge.y);
	COLOR = tone * original;
	COLOR.a *= strength;
}
