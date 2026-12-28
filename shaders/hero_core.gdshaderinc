// 即時 3D 角色共用光照：月光照場景的遮罩逐點判斷，環境光用場景探針，反光用場景全景。
// 第四／五輪升級：支援紋理遮罩鏽蝕／暗金浮雕（detail_patina）與能力變色甲縫光脈（detail_vein，主色＋點綴雙色，禁純色整件染色）。
uniform vec4 dye = vec4(1.0, 1.0, 1.0, 0.0);
uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emi_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D patina_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D vein_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D moon_tex : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D pano_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 floor_rect = vec4(-11.0, -8.0, 22.0, 16.0);
uniform float floor_y = 0.0;
uniform float rim = 1.0;
uniform vec3 rim_col = vec3(0.55, 0.75, 1.0);
uniform vec3 moon_dir = vec3(0.589, -0.661, 0.464);
uniform vec3 amb[6];
uniform float amb_power = 1.0;
uniform float env_power = 1.0;
uniform float pano_range = 4.0;
uniform float rough_mul = 1.0;
uniform float metal_mul = 1.0;
uniform float use_orm = 1.0;
uniform float use_nrm = 1.0;
uniform float wrap = 0.0;
uniform vec3 scatter = vec3(1.0, 0.35, 0.22);
uniform float emi_power = 0.0;
uniform float moon_on = 1.0;

// 七階／套裝材質分級（靠紋理遮罩混合鏽斑、浮雕、金屬度，不是單純染色）
uniform vec3 grade_tint = vec3(1.0, 1.0, 1.0);
uniform float grade_sat = 1.0;
uniform float patina_amt = 0.0;
uniform vec3 patina_col = vec3(0.4, 0.25, 0.15);
uniform float tier_level = 2.0; // 1=廢物 2=普通 3=精良 4=稀有 5=史詩 6=傳說 7=暗金

// 能力變色（只沿甲縫、刀刃邊緣與符文裂脈發光；主色＋第二強點綴色）
uniform vec3 ab_primary = vec3(0.0, 0.0, 0.0);
uniform vec3 ab_accent = vec3(0.0, 0.0, 0.0);
uniform float ab_power = 0.0;      // 強度：低階為 0，高階漸強，6 件套最亮
uniform float ab_pattern = 0.0;    // 0=毒 1=電 2=火 3=冰 4=血 5=影 6=聖（動態節奏與紋理通道不同）
uniform float vfx_bright = 0.85;   // 設定裡的特效亮度倍率
uniform float is_weapon = 0.0;

varying vec3 world_p;
varying float moon_v;
varying vec3 local_p;

vec3 ambient_cube(vec3 n) {
	vec3 q = n * n;
	return q.x * (n.x > 0.0 ? amb[0] : amb[1]) + q.y * (n.y > 0.0 ? amb[2] : amb[3]) + q.z * (n.z > 0.0 ? amb[4] : amb[5]);
}
float moon_at(vec3 p) {
	vec3 g = p - moon_dir * ((p.y - floor_y) / moon_dir.y);
	vec2 uv = (vec2(g.x, -g.z) - floor_rect.xy) / floor_rect.zw;
	return textureLod(moon_tex, uv, 0.0).r;
}
vec3 pano(vec3 d, float rough) {
	vec2 uv = vec2(atan(d.x, -d.z) / 6.28318530718 + 0.5, 0.5 - asin(clamp(d.y, -1.0, 1.0)) / 3.14159265359);
	vec3 c = textureLod(pano_tex, uv, 1.5 + sqrt(rough) * 5.0).rgb;
	return c * c * pano_range;
}
uniform float lay = 0.0;
void vertex() {
	local_p = VERTEX;
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (lay > 0.5 && world_p.y < floor_y + 0.05) {
		float up = floor_y + 0.05 * exp((world_p.y - floor_y - 0.05) / 0.05) - world_p.y;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, up, 0.0);
		world_p.y += up;
	}
}
void light() {
	vec3 h = normalize(VIEW + LIGHT);
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 0.02);
	float nh = max(dot(NORMAL, h), 0.0);
	float vh = max(dot(VIEW, h), 0.0);
	float on = LIGHT_IS_DIRECTIONAL ? moon_v : 1.0;
	float c = max(nl, 0.0);
	float soft_w = LIGHT_IS_DIRECTIONAL ? wrap : max(wrap, 0.8);
	float w = clamp((nl + soft_w) / (1.0 + soft_w), 0.0, 1.0);
	if (!LIGHT_IS_DIRECTIONAL) c = w * w;
	vec3 soft = mix(vec3(c), mix(vec3(c), vec3(w), scatter), step(0.001, wrap));
	vec3 rad = LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : min(ATTENUATION, 0.62)) * on;
	DIFFUSE_LIGHT += soft * rad / PI;
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float k = a * 0.5;
	float vis = 0.25 / ((c * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
#ifdef R17_SKIN
	f0 = mix(f0, vec3(0.0272), r17_coverage);
#endif
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
	SPECULAR_LIGHT += min(a2 / (PI * d * d) * vis, 24.0) * f * c * rad;
}
vec3 rim_light(vec3 n_view, vec3 view, mat4 inv_view) {
	vec3 n = normalize((inv_view * vec4(n_view, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(n_view, view), 0.0, 1.0), 2.6);
	edge = min(edge, 0.70) * (1.0 - 0.6 * lay);
	vec3 rc = mix(rim_col, ab_primary, clamp(ab_power * 0.45 * vfx_bright, 0.0, 0.65));
	return rc * rim * edge * smoothstep(-0.15, 0.75, dot(n, normalize(vec3(-0.25, 0.62, -0.74)))) * 1.95;
}
void surface(vec2 uv, vec3 n_view, vec3 view, mat4 inv_view, inout vec3 albedo, inout float rough, inout float metal, out float occ, out vec3 irr, out vec3 rad) {
	vec4 t = texture(col_tex, uv);
	vec3 orm = mix(vec3(1.0, 0.6, 0.0), texture(orm_tex, uv).rgb, use_orm);
	albedo = t.rgb;
	// 七階與套裝質感分級（依 detail_patina 貼圖遮罩，非均勻染色）
	vec2 p_uv = uv * 2.6 + local_p.xy * 0.65;
	vec3 pat = texture(patina_tex, p_uv).rgb;
	float lum = dot(albedo, vec3(0.30, 0.59, 0.11));
	albedo = mix(vec3(lum), albedo, grade_sat) * grade_tint;
	if (patina_amt > 0.01) {
		if (tier_level < 1.5) {
			// 一階廢物：徹底去飽和＋厚重鏽斑與粗麻污漬，高粗糙、無反光，一眼看出寒酸破爛
			albedo = mix(vec3(lum), albedo, 0.20) * vec3(0.56, 0.50, 0.44);
			float rust_m = smoothstep(0.32, 0.72, pat.r) * max(patina_amt, 0.75);
			albedo = mix(albedo, patina_col * (0.40 + 0.55 * lum), rust_m);
			orm.g = max(orm.g, 0.88);
			orm.b = min(orm.b, 0.14);
		} else {
			// 高階／套裝：雕紋浮雕金飾與深色暗金縫隙對比
			float fil_m = smoothstep(0.42, 0.80, pat.g) * patina_amt;
			float crev_m = smoothstep(0.48, 0.86, pat.b) * patina_amt * 0.65;
			albedo = mix(albedo, patina_col * (0.55 + 0.65 * lum), fil_m * 0.55);
			albedo *= (1.0 - crev_m * 0.52);
			orm.b = clamp(orm.b + fil_m * 0.35, 0.0, 1.0);
			orm.g = clamp(orm.g - fil_m * 0.18, 0.14, 1.0);
		}
	}
	if (dye.a > 0.0) {
		float l = dot(albedo, vec3(0.30, 0.59, 0.11));
		albedo = mix(albedo, mix(albedo, vec3(l), 0.65) * dye.rgb * 1.25, dye.a * (1.0 - 0.75 * orm.b * use_orm));
	}
	rough = clamp(orm.g * rough_mul, 0.08, 1.0);
	metal = clamp(orm.b * metal_mul, 0.0, 1.0);
	occ = mix(1.0, orm.r, 0.85);
	vec3 n = normalize((inv_view * vec4(n_view, 0.0)).xyz);
	vec3 v = normalize((inv_view * vec4(view, 0.0)).xyz);
	irr = ambient_cube(n) * amb_power * occ;
	rad = pano(reflect(-v, n), rough) * env_power * occ;
}
vec3 ability_seam_glow(vec2 uv, vec3 n_view, vec3 view) {
	if (ab_power <= 0.01 || tier_level < 2.5) return vec3(0.0);
	float t = TIME;
	vec3 orm = mix(vec3(1.0, 0.6, 0.0), texture(orm_tex, uv).rgb, use_orm);
	float crevice = clamp(1.0 - orm.r * 1.05, 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(n_view, view), 0.0, 1.0), 2.1);
	vec2 flow = uv * 2.4 + local_p.xz * 0.85;
	float pulse = 1.0;
	float mask = 0.0;
	if (ab_pattern < 0.5) {
		// 毒：細緻紫霧沿深甲縫緩慢滲出（不蓋滿整件甲）
		vec3 vn = texture(vein_tex, flow + vec2(sin(t * 0.7) * 0.06, -t * 0.16)).rgb;
		mask = smoothstep(0.64, 0.92, vn.g) * (0.35 + 0.65 * crevice) + smoothstep(0.75, 0.98, vn.b) * 0.45;
		pulse = 0.80 + 0.20 * sin(t * 2.6 + local_p.y * 5.0);
	} else if (ab_pattern < 1.5) {
		// 電：細利黃色電流在甲縫跳躍
		vec3 vn = texture(vein_tex, flow * 1.2 + vec2(t * 0.85, -t * 0.40)).rgb;
		float zap = pow(0.5 + 0.5 * sin(t * 17.0 + local_p.y * 12.0), 3.0);
		mask = smoothstep(0.68, 0.94, vn.r) * (0.50 + 0.50 * zap) + edge * smoothstep(0.60, 0.92, vn.r) * 0.55;
		pulse = 0.85 + 0.35 * zap;
	} else if (ab_pattern < 2.5) {
		// 火：燒紅刃緣與深縫熔紋
		vec3 vn = texture(vein_tex, flow + vec2(0.0, -t * 0.36)).rgb;
		mask = (edge * (0.28 + 0.48 * is_weapon) + smoothstep(0.68, 0.94, vn.r) * 0.65 + smoothstep(0.78, 0.98, vn.b) * 0.55);
		pulse = 0.82 + 0.22 * sin(t * 6.0 + local_p.x * 6.0);
	} else if (ab_pattern < 3.5) {
		// 冰：銳利霜稜細線與點狀冰晶閃光
		vec3 vn = texture(vein_tex, flow * 1.3).rgb;
		mask = smoothstep(0.70, 0.95, vn.r) * 0.55 + smoothstep(0.76, 0.98, vn.b) * 0.85 + edge * 0.26;
		pulse = 0.88 + 0.12 * sin(t * 2.2 + local_p.z * 8.0);
	} else if (ab_pattern < 4.5) {
		// 吸血／流血：規律心跳暗紅縫脈
		vec3 vn = texture(vein_tex, flow + vec2(0.0, t * 0.10)).rgb;
		float beat = pow(max(0.0, sin(t * 3.8)), 4.0) + 0.50 * pow(max(0.0, sin(t * 3.8 - 0.65)), 6.0);
		mask = (smoothstep(0.64, 0.92, vn.g) + crevice * 0.45) * (0.45 + 0.65 * beat);
		pulse = 0.78 + 0.38 * beat;
	} else if (ab_pattern < 5.5) {
		// 暗影：黑紫煙緣與深縫幽脈
		vec3 vn = texture(vein_tex, flow + vec2(sin(t * 0.5) * 0.14, -t * 0.20)).rgb;
		mask = (smoothstep(0.64, 0.92, vn.g) * 0.70 + edge * 0.38);
		pulse = 0.76 + 0.24 * cos(t * 2.4 + local_p.y * 4.0);
	} else {
		// 神聖：溫潤白金細紋浮光
		vec3 vn = texture(vein_tex, flow * 1.1 + vec2(0.0, -t * 0.12)).rgb;
		mask = smoothstep(0.70, 0.95, vn.r) * 0.50 + smoothstep(0.76, 0.98, vn.b) * 0.80 + edge * 0.25;
		pulse = 0.86 + 0.14 * sin(t * 3.0);
	}
	float weapon_boost = mix(0.36, 0.92, is_weapon);
	vec3 acc = ab_accent * smoothstep(0.74, 0.96, texture(vein_tex, flow * 1.6 - vec2(t * 0.22, 0.0)).b) * 0.45;
	return (ab_primary * mask + acc) * ab_power * pulse * weapon_boost * vfx_bright;
}
