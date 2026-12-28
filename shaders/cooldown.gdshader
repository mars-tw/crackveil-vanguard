shader_type canvas_item;
// 冷卻遮罩：從正上方逆時針退開，邊緣一個像素的漸層，沒有鋸齒。
uniform float left = 0.0;
varying vec4 mul;
void vertex() { mul = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 p = UV - vec2(0.5);
	float a = atan(-p.x, -p.y) / TAU;      // 上方是 0，往左轉一圈到 1
	a = a < 0.0 ? a + 1.0 : a;
	float soft = 0.8 / max(length(p / fwidth(UV)) * TAU, 1.0) + 0.0005;
	float on = smoothstep(-soft, soft, left - a) * smoothstep(-soft, soft, a + soft * 2.0);
	on = left >= 0.999 ? 1.0 : left <= 0.001 ? 0.0 : on;
	COLOR = vec4(t.rgb * mul.rgb, t.a * mul.a * on);
}
