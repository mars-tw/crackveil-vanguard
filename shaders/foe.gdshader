shader_type canvas_item;
// 圖集角色融進場景，跟 3D 主角同一套：現場光染色、月光側光、火盆暖光、腳邊壓暗、同一條對比曲線、受擊閃白、出手前由暗變亮。
// 逐格取同張圖集內的透明度差，村民不加戰鬥冷光。
uniform float battle_light = 0.0;
uniform vec4 box;                    // 這一格在圖上的範圍（像素）
uniform float foot_y = 0.0;
uniform float tall_px = 300.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.62, 0.78, 1.0, 1.0);
uniform float rim_power = 0.9;
uniform float warm_power = 0.0;
uniform float warm_side = 1.0;
uniform float flash = 0.0;
uniform float hot = 0.0;
uniform float sat = 1.0;
uniform float fade = 1.0;
uniform float contrast = 1.06;
uniform float shown = 0.0;          // 王倒下後不變暗，留到寶物拿走
uniform float alive = 1.0;          // 活著：眼睛和裂縫的冷光；死了就滅
uniform vec2 snuff = vec2(1.0);      // 左右兩盞燈還亮不亮（持燈長）
uniform float body = 0.74;          // 身體壓暗，跟亮的石地拉開
// 用巨集，不把 TEXTURE 當參數傳（gl_compatibility 會報錯）
#define A_AT(q) (((q).x < box.x || (q).y < box.y || (q).x > box.x + box.z || (q).y > box.y + box.w) ? 0.0 : texture(TEXTURE, (q) / size).a)
// 引擎的壓暗、半透明從這裡帶進來；自己寫 COLOR 會蓋掉它
varying vec4 mul;
void vertex() { mul = COLOR; }
void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 px = UV * size;
	vec4 c = texture(TEXTURE, UV);
	vec2 rim_ = min(px - box.xy, box.xy + box.zw - px);      // 靠格子邊淡掉，不會撈到隔壁格
	c.a *= clamp(min(rim_.x, rim_.y) / 1.5, 0.0, 1.0);
	float up = clamp((foot_y - (px.y - box.y)) / tall_px, 0.0, 1.0);
	float k = clamp(c.a - A_AT(px - vec2(2.2, 2.6)), 0.0, 1.0);
	float reach = clamp(box.w * 0.021, 2.4, 6.0);
	float outer = min(A_AT(px + vec2(-reach, reach * 0.37)), A_AT(px + vec2(reach, -reach * 0.72)));
	float edge = max(k, clamp(c.a - outer, 0.0, 1.0)) * battle_light;
	float w = clamp(c.a - A_AT(px + vec2(4.4 * warm_side, 0.4)), 0.0, 1.0);
	float l = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 col = mix(vec3(l), c.rgb, sat);
	col *= pow(max(l, 1e-4), contrast) / max(l, 1e-4);
	float cold = smoothstep(0.16, 0.42, c.b - max(c.r, c.g * 0.90)) * smoothstep(0.34, 0.75, c.b);
	float on = mix(snuff.x, snuff.y, smoothstep(0.46, 0.54, (px.x - box.x) / box.z));
	float blue = smoothstep(0.03, 0.16, c.b - c.r) * smoothstep(0.20, 0.45, c.b);
	col = mix(col, vec3(l * 0.32), blue * (1.0 - on));      // 滅掉的燈變成暗玻璃
	cold *= on;
	col *= tint.rgb * mix(0.55, body, max(alive, shown)) * mix(0.62, 1.0, smoothstep(0.0, 0.34, up));
	float sh = clamp(1.0 - l / 0.38, 0.0, 1.0);
	col = col * (1.0 + sh * vec3(-0.08, -0.02, 0.16)) + sh * vec3(0.004, 0.006, 0.020);
	vec3 coldlight = mix(vec3(0.19,0.63,0.98),vec3(1.0,0.30,0.10),hot);
	col += coldlight * edge * (0.48 + up * 0.36) * alive;
	col += edge * flash * vec3(1.15,1.08,0.91);
	col += vec3(0.028,0.044,0.069) * sh * alive * battle_light;
	col += rim.rgb * k * rim_power * (0.30 + l) * smoothstep(0.02, 0.35, up);
	col += vec3(1.0, 0.55, 0.22) * w * warm_power * (0.35 + l);
	col += mix(vec3(0.16, 0.52, 1.0), vec3(1.0, 0.24, 0.10), hot) * cold * alive * mix(0.80, 1.90, hot);
	col += vec3(0.95, 0.30, 0.16) * hot * l * 0.10;      // 出手前只有眼睛和裂縫變紅，身體只帶一點餘光
	COLOR = vec4(mix(col, vec3(1.0, 0.98, 0.94), flash * 0.34) * mul.rgb, c.a * fade * mul.a);
}
