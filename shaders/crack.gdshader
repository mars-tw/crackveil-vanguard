shader_type canvas_item;
render_mode blend_premul_alpha;
// 地面被砸裂。貼圖是真的把石板切開、壓陷、翹起來算出來的：R 比平地暗多少、G 比平地亮多少、B 離中心多遠、A 縫底透上來的光。
// 乘在原本的地板上，所以石板、木板都對得起來。沒有任何畫上去的線。
uniform float grow = 0.0;
uniform float heat = 0.0;
uniform float dim = 1.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float on = 1.0 - smoothstep(grow * 1.10 - 0.22, grow * 1.10, t.b);
	float flick = 0.88 + 0.12 * sin(TIME * 13.0 + t.b * 19.0);
	float h = t.a * heat * flick;
	vec3 hot = mix(vec3(0.85, 0.07, 0.01), vec3(1.0, 0.58, 0.20), smoothstep(0.35, 0.95, t.a)) * h * 1.25;
	COLOR = vec4((vec3(0.44, 0.52, 0.70) * t.g * 0.9 + hot) * on * dim, t.r * on * dim);
}
