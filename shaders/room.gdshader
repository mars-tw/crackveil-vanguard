shader_type canvas_item;
// 場地底圖和遮擋物共用：整體壓暗一點，隊長的提燈真的把腳邊的石頭照亮（乘在石頭顏色上，不是疊一塊光）。
uniform vec2 lamp = vec2(-9999.0);
uniform float reach = 300.0;                       // 燈照多遠（像素）
uniform vec3 lamp_col = vec3(1.55, 0.70, 0.24);
uniform float lamp_power = 1.0;
uniform float night = 0.86;
uniform vec3 wash = vec3(1.0);                       // 整間染成別的天色（血月）；火盆的暖光本來就偏紅，不太受影響
uniform vec2 cold[2];                                // 冷燈（或還沒點的火盆）在哪：把那一圈烤進底圖的暖光換成冷光
uniform float cold_far = 0.0;
uniform float cold_out = 0.0;
varying vec2 at;
// 只有腳點比隊長靠近鏡頭的物件才降低透明度。地板與後方建物保持原來的光影。
uniform vec3 hero_focus = vec3(-9999.0);
uniform vec2 shore = vec2(0.0);
varying float front_y;
// 引擎的壓暗、半透明從這裡帶進來；自己寫 COLOR 會蓋掉它
varying vec4 mul;
void vertex() {
	mul = COLOR;
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	front_y = MODEL_MATRIX[3].y;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (cold_far > 0.0) {
		vec2 a0 = (at - cold[0]) / vec2(1.0, 0.8);
		vec2 a1 = (at - cold[1]) / vec2(1.0, 0.8);
		float w = clamp(1.0 - sqrt(min(dot(a0, a0), dot(a1, a1))) / cold_far, 0.0, 1.0);
		w = smoothstep(0.0, 0.5, w);
		float y = dot(c.rgb, vec3(0.30, 0.59, 0.11));
		c.rgb = mix(c.rgb, mix(vec3(0.42, 0.78, 1.45), vec3(0.52, 0.62, 0.86), cold_out) * y * mix(1.15, 0.62, cold_out), w);
	}
	c.rgb *= wash;
	float d = length((at - lamp) / vec2(1.0, 0.74)) / reach;
	float k = clamp(1.0 - d, 0.0, 1.0);
	float f = k * k * (3.0 - 2.0 * k) * (0.45 + 0.55 * k);      // 平滑淡到 0，看不出邊
	vec3 o = c.rgb * (night + lamp_col * f * lamp_power);
	float m = max(o.r, max(o.g, o.b));      // 壓亮度但保住色相，白石頭才不會照成黃綠
	if (m > 0.8) o *= (0.8 + 0.2 * (1.0 - exp(-(m - 0.8) / 0.45))) / m;
	COLOR = vec4(o * mul.rgb, c.a * mul.a);
	if (front_y == 0.0 && shore.x > 0.0) {
		vec2 edge_px = min(UV, 1.0 - UV) / TEXTURE_PIXEL_SIZE;
		vec2 fade = smoothstep(vec2(0.0), shore, edge_px);
		COLOR.a *= fade.x * fade.y;
	}
	if (hero_focus.z > 0.0 && front_y > hero_focus.y) {
		vec2 delta = (at - hero_focus.xy) / hero_focus.z;
		delta.y += 0.78;
		float edge = length(delta / vec2(1.12, 1.45));
		COLOR.a *= mix(0.07, 1.0, smoothstep(0.62, 1.0, edge));
	}
}
