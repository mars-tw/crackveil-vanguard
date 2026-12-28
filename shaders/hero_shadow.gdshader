shader_type canvas_item;
// 地上的影子：從月亮方向拍的剪影攤到地上。離腳越遠越糊；本來就照不到月光的地方不再加黑。
uniform sampler2D moon_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-11.0, -8.0, 22.0, 16.0);
uniform vec2 g0; uniform vec2 gu; uniform vec2 gv;
uniform float power = 0.62;
uniform float reach = 1.6;
uniform vec2 foot;
void fragment() {
	vec2 g = g0 + gu * UV.x + gv * UV.y;
	float far = clamp(length(g - foot) / reach, 0.0, 1.0);
	vec2 r = vec2(mix(0.004, 0.030, far));
	float a = texture(TEXTURE, UV).a * 0.20;
	for (int i = 0; i < 8; i++) {
		float t = float(i) * 0.7853982;
		vec2 d = vec2(cos(t), sin(t)) * r;
		a += texture(TEXTURE, UV + d).a * 0.06 + texture(TEXTURE, UV + d * 0.5).a * 0.04;
	}
	vec2 m = (g - floor_rect.xy) / floor_rect.zw;
	float lit = texture(moon_tex, m).r;
	COLOR = vec4(0.012, 0.016, 0.055, a * power * lit * mix(1.0, 0.72, far));
}
