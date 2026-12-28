shader_type spatial;
render_mode cull_back;

// 1 身體（含上臂、前臂、頸圈），2 舊臉，3 拾燈人頭部混合材質。
uniform float r17_region = 1.0;
uniform float r17_collar = 0.0;
varying float r17_coverage;
#define R17_SKIN
#include "hero_core.gdshaderinc"

void fragment() {
	bool body_region = r17_region < 1.5;
	bool lamp_region = r17_region > 2.5;
	// 身體沒有獨立法線，取既有皮膚法線中間的微紋，避開四周延展區。
	vec2 detail_uv = body_region ? UV * 0.56 + vec2(0.22) : UV;
	vec2 slope = (texture(nrm_tex, detail_uv).rg * 2.0 - 1.0) * use_nrm;
	if (body_region) slope *= 1.10;
	float nz = sqrt(max(0.0, 1.0 - dot(slope, slope)));
	NORMAL = normalize(TANGENT * slope.x + BINORMAL * slope.y + NORMAL * nz);

	float occ; vec3 irr; vec3 rad; vec3 al; float ro; float me;
	surface(UV, NORMAL, VIEW, INV_VIEW_MATRIX, al, ro, me, occ, irr, rad);
	// lamp_face 同一張 UV 也有眉髮、眼睛和布。僅讓有膚色的部分吃到修正。
	float warm = smoothstep(0.012, 0.065, al.r - al.g) * smoothstep(0.045, 0.17, al.r);
	warm *= 1.0 - smoothstep(0.0, 0.045, al.b - al.g);
	r17_coverage = lamp_region ? warm : 1.0;
	float skin_rough = 0.64;
	if (body_region) {
		float grain = clamp(3.0 * length(slope) + 1.5 * (0.34 - dot(al, vec3(0.3, 0.59, 0.11))) - 0.08, -0.5, 0.5);
		skin_rough = 0.69 + 0.08 * grain;
		al *= vec3(0.91, 0.86, 0.83);
		// Only the recessed collar mesh sits under the jaw and behind the vest.
		al *= mix(vec3(1.0), vec3(0.38, 0.33, 0.30), r17_collar);
		skin_rough += 0.026 * r17_collar;
	} else if (lamp_region) {
		float under_jaw = clamp(UV2.x, 0.0, 1.0);
		al *= mix(vec3(1.0), vec3(0.29, 0.245, 0.21), under_jaw * warm);
		skin_rough = max(0.60, 0.65 + 0.40 * (ro - 0.62)) + 0.06 * under_jaw;
	}
	ALBEDO = al;
	ROUGHNESS = mix(ro, skin_rough, r17_coverage);
	METALLIC = mix(me, 0.0, r17_coverage);
	SPECULAR = mix(0.50, 0.34, r17_coverage);
	IRRADIANCE = vec4(irr, 1.0);
	RADIANCE = vec4(rad, 1.0);
	EMISSION = rim_light(NORMAL, VIEW, INV_VIEW_MATRIX) * mix(1.0, 0.68, r17_coverage);
	moon_v = mix(1.0, moon_at(world_p), moon_on);
}
