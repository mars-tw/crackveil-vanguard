shader_type spatial;
render_mode cull_back;
#include "hero_core.gdshaderinc"
void fragment() {
	vec3 b = texture(nrm_tex, UV).rgb * 2.0 - 1.0;
	b.z = sqrt(max(0.0, 1.0 - dot(b.xy, b.xy)));
	NORMAL = normalize(mix(NORMAL, TANGENT * b.x + BINORMAL * b.y + NORMAL * b.z, use_nrm));
	float occ; vec3 irr; vec3 rad; vec3 al; float ro; float me;
	surface(UV, NORMAL, VIEW, INV_VIEW_MATRIX, al, ro, me, occ, irr, rad);
	ALBEDO = al;
	ROUGHNESS = ro;
	METALLIC = me;
	SPECULAR = 0.5;
	IRRADIANCE = vec4(irr, 1.0);
	RADIANCE = vec4(rad, 1.0);
	vec3 base_emi = texture(emi_tex, UV).rgb * emi_power * vfx_bright;
	if (ab_power > 0.01 && dot(base_emi, vec3(1.0)) > 0.01) {
		float e_lum = dot(base_emi, vec3(0.33, 0.50, 0.17));
		base_emi = mix(base_emi, ab_primary * e_lum * 2.2, clamp(ab_power * 0.72, 0.0, 0.85));
	}
	EMISSION = base_emi + ability_seam_glow(UV, NORMAL, VIEW) + rim_light(NORMAL, VIEW, INV_VIEW_MATRIX);
	moon_v = mix(1.0, moon_at(world_p), moon_on);
}
