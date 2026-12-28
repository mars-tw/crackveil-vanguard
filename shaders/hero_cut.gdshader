shader_type spatial;
render_mode cull_disabled;
#include "hero_core.gdshaderinc"
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 b = texture(nrm_tex, UV).rgb * 2.0 - 1.0;
	b.z = sqrt(max(0.0, 1.0 - dot(b.xy, b.xy)));
	NORMAL = normalize(mix(NORMAL, TANGENT * b.x + BINORMAL * b.y + NORMAL * b.z, use_nrm));
	float occ; vec3 irr; vec3 rad; vec3 al; float ro; float me;
	surface(UV, NORMAL, VIEW, INV_VIEW_MATRIX, al, ro, me, occ, irr, rad);
	ALPHA = texture(col_tex, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = al;
	ROUGHNESS = ro;
	METALLIC = me;
	SPECULAR = 0.5;
	IRRADIANCE = vec4(irr, 1.0);
	RADIANCE = vec4(rad, 1.0);
	EMISSION = texture(emi_tex, UV).rgb * emi_power + rim_light(NORMAL, VIEW, INV_VIEW_MATRIX);
	moon_v = mix(1.0, moon_at(world_p), moon_on);
}
