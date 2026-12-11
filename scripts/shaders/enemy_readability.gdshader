shader_type canvas_item;

// R94 A2: every enemy reads as the hostile side against the blue-grey floors.
// Built on hero_silhouette.gdshader's neighbour-alpha edge. A one-texel edge is
// under 1px once the 128px atlas cells are scaled down on phones, so the edge
// is at least edge_texels wide and at least edge_screen_px screen pixels wide
// (small sprites get more texels), up to edge_max_texels.
// The taps never leave the frame's own atlas cell, so a neighbouring frame in
// the atlas can never draw a false edge.
// The outline is traced around each animation frame's own silhouette, so it
// follows the frame-by-frame poses; nothing here moves or scales the sprite.
// tools/check_sprite_luminance.py --runtime reads these defaults and runs the
// same colour maths over the real atlases (keep both in step).
uniform vec4 edge_color = vec4(1.0, 0.36, 0.24, 0.95);
uniform float edge_texels = 2.5;
uniform float edge_screen_px = 2.5;
uniform float edge_max_texels = 4.0;
uniform float cell_texels = 128.0;
// Low-saturation parts (grey armour, black cloth) lean toward the hostile warm hue.
uniform vec3 hostile_hue = vec3(1.0, 0.5, 0.4);
uniform float hostile_grade = 0.4;
uniform float grade_sat_low = 0.08;
uniform float grade_sat_high = 0.45;
// Luminance curve L^gamma: lifts the dark art off the dark floor, keeps hue and saturation.
uniform float tone_gamma = 0.8;
varying vec4 vertex_tint;

void vertex() {
	// Vertex COLOR carries modulate and self_modulate: stage tint, hit flash,
	// death fade and the boss see-through all keep working.
	vertex_tint = COLOR;
}

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec2 per_pixel = fwidth(UV) / texel;
	float reach_texels = clamp(edge_screen_px * max(per_pixel.x, per_pixel.y), edge_texels, edge_max_texels);
	vec2 reach = texel * reach_texels;
	vec2 cell = texel * cell_texels;
	vec2 lo = floor(UV / cell) * cell + texel * 0.5;
	vec2 hi = lo + cell - texel;
	vec4 body = texture(TEXTURE, UV);
	float neighbor = max(max(texture(TEXTURE, clamp(UV + vec2(reach.x, 0.0), lo, hi)).a,
		texture(TEXTURE, clamp(UV - vec2(reach.x, 0.0), lo, hi)).a),
		max(texture(TEXTURE, clamp(UV + vec2(0.0, reach.y), lo, hi)).a,
		texture(TEXTURE, clamp(UV - vec2(0.0, reach.y), lo, hi)).a));
	float edge = clamp(neighbor - body.a, 0.0, 1.0) * edge_color.a;
	vec3 c = body.rgb;
	float hi_c = max(c.r, max(c.g, c.b));
	float lo_c = min(c.r, min(c.g, c.b));
	float sat = hi_c > 0.000001 ? (hi_c - lo_c) / hi_c : 0.0;
	float grade = hostile_grade * (1.0 - smoothstep(grade_sat_low, grade_sat_high, sat));
	c *= mix(vec3(1.0), hostile_hue, grade);
	float luma = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0001);
	c = min(c * (pow(luma, tone_gamma) / luma), vec3(1.0));
	COLOR = vec4(mix(edge_color.rgb, c * vertex_tint.rgb, body.a),
		max(body.a, edge) * vertex_tint.a);
}
