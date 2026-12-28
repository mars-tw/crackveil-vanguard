shader_type canvas_item;
render_mode blend_premul_alpha;
// 角色小視窗貼回場景：調成和底圖同一套對比與色偏，外緣補一道細墨線。
uniform float flash = 0.0;
uniform float contrast = 1.06;
uniform float sat = 1.06;
uniform float ink = 0.55;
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
	vec2 px = TEXTURE_PIXEL_SIZE * 1.2;
	float e = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a), min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	c *= 1.0 - ink * clamp(a - e, 0.0, 1.0);
	c = mix(c, vec3(1.0, 0.98, 0.94), flash * 0.34);
	c += halo * (0.05 * l + 0.55 * clamp(a - e, 0.0, 1.0) * (0.75 + 0.25 * sin(TIME * 2.6)));
	c += vec3(0.30, 0.52, 0.85) * shell * (0.10 + 0.75 * clamp(a - e, 0.0, 1.0));
	COLOR = vec4(c * a * mul.rgb * mul.a, a * mul.a);
}
