shader_type canvas_item;
render_mode blend_premul_alpha;
// 角色小視窗貼回場景：調成和底圖同一套對比與色偏，外緣補一道細墨線。
uniform float flash = 0.0;
uniform float contrast = 1.06;
uniform float sat = 1.06;
uniform float ink = 0.55;
uniform float field = 0.0;
uniform vec3 halo = vec3(0.0);       // 100 級以後衣服邊緣透出來的光
uniform float shell = 0.0;      // 護盾還剩多少
// 引擎的壓暗、半透明從這裡帶進來；自己寫 COLOR 會蓋掉它
varying vec4 mul;
void vertex() { mul = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float a = t.a;
	vec3 c = a > 0.004 ? t.rgb / a : vec3(0.0);
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	c *= pow(l, contrast) / l;
	l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = l + (c - l) * sat;
	float sh = clamp(1.0 - l / 0.38, 0.0, 1.0);
	c = c * (1.0 + sh * vec3(-0.08, -0.02, 0.16)) + sh * vec3(0.004, 0.006, 0.020);
	vec2 px = TEXTURE_PIXEL_SIZE * mix(1.2,3.4,field);
	float e = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a), min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	// 暖光只落在本幀人物的輪廓與金屬亮面。保留護盾與套裝各自的色澤。
	float edge = clamp(a - e, 0.0, 1.0);
	c *= 1.0 - ink * edge * (1.0-field);
	c += field * (c * vec3(0.24,0.19,0.11) + sh * vec3(0.047,0.029,0.018));
	c += edge * (field * vec3(0.97,0.68,0.24) + flash * vec3(0.8,0.94,1.0));
	c = mix(c, vec3(1.0, 0.98, 0.94), flash * 0.34);
	c += halo * (0.05 * l + 0.55 * clamp(a - e, 0.0, 1.0) * (0.75 + 0.25 * sin(TIME * 2.6)));
	c += vec3(0.30, 0.52, 0.85) * shell * (0.10 + 0.75 * clamp(a - e, 0.0, 1.0));
	COLOR = vec4(c * a * mul.rgb * mul.a, a * mul.a);
}
