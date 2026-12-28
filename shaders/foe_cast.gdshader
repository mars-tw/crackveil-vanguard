shader_type canvas_item;
// 影子：當下這一格的剪影投到地上，離腳越遠越淡越糊。取樣不超出這一格，免得撈到隔壁。
uniform vec4 box;
uniform float power = 0.5;
uniform float foot_y = 0.0;
uniform float tall_px = 300.0;
// 用巨集，不把 TEXTURE 當參數傳（gl_compatibility 會報錯）
#define A_AT(q) (((q).x < box.x || (q).y < box.y || (q).x > box.x + box.z || (q).y > box.y + box.w) ? 0.0 : texture(TEXTURE, (q) / size).a)
void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 px = UV * size;
	// 靠格子邊兩三個像素淡掉：縮小顯示時才不會撈到隔壁格，變成一條細線
	vec2 rim_ = min(px - box.xy, box.xy + box.zw - px);
	float inside = clamp((min(rim_.x, rim_.y) - 0.5) / 2.5, 0.0, 1.0);
	float up = clamp((foot_y - (px.y - box.y)) / tall_px, 0.0, 1.0);
	float r = mix(1.5, 9.0, up);
	float a = A_AT(px) * 0.28;
	a += (A_AT(px + vec2(r, 0.0)) + A_AT(px - vec2(r, 0.0)) + A_AT(px + vec2(0.0, r)) + A_AT(px - vec2(0.0, r))) * 0.11;
	r *= 0.7;
	a += (A_AT(px + vec2(r, r)) + A_AT(px - vec2(r, r)) + A_AT(px + vec2(r, -r)) + A_AT(px - vec2(r, -r))) * 0.07;
	COLOR = vec4(0.012, 0.016, 0.055, a * inside * power * mix(1.0, 0.35, up));
}
