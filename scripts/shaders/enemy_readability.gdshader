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
// R94.1: a crowd of regular enemies all in a strong red-orange outline read as
// a red wall and diluted the red danger cues (play report: landscape 010/014,
// iPad 024, phone 072). Regular enemies (marked = 0) get a thin, half-clear
// warm edge; elites and bosses (marked = 1, enemy.gd's second shared material)
// keep the A2 outline (marked_* below). Both tiers keep the warm grade and
// tone lift, so every enemy still reads as the hostile side.
uniform float marked = 0.0;
uniform vec4 edge_color = vec4(1.0, 0.6, 0.4, 0.5);
uniform float edge_texels = 1.5;
uniform float edge_screen_px = 1.5;
uniform float edge_max_texels = 2.0;
uniform vec4 marked_edge_color = vec4(1.0, 0.36, 0.24, 0.95);
uniform float marked_edge_texels = 2.5;
uniform float marked_edge_screen_px = 2.5;
uniform float marked_edge_max_texels = 4.0;
uniform float cell_texels = 128.0;
// Low-saturation parts (grey armour, black cloth) lean toward the hostile warm hue.
uniform vec3 hostile_hue = vec3(1.0, 0.5, 0.4);
// R94.1: 0.4 -> 0.55. With the regular tier's light edge the grey tank fell to
// saturation 0.29-0.32 under four stage tints; a slightly warmer body keeps every
// enemy above the 0.32 gate (check_sprite_luminance.py --runtime, both tiers).
uniform float hostile_grade = 0.55;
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
	vec4 tier_edge = mix(edge_color, marked_edge_color, marked);
	float tier_texels = mix(edge_texels, marked_edge_texels, marked);
	float tier_max = mix(edge_max_texels, marked_edge_max_texels, marked);
	float reach_texels = clamp(mix(edge_screen_px, marked_edge_screen_px, marked) * max(per_pixel.x, per_pixel.y), tier_texels, tier_max);
	vec2 reach = texel * reach_texels;
	vec2 cell = texel * cell_texels;
	vec2 lo = floor(UV / cell) * cell + texel * 0.5;
	vec2 hi = lo + cell - texel;
	vec4 body = texture(TEXTURE, UV);
	float neighbor = max(max(texture(TEXTURE, clamp(UV + vec2(reach.x, 0.0), lo, hi)).a,
		texture(TEXTURE, clamp(UV - vec2(reach.x, 0.0), lo, hi)).a),
		max(texture(TEXTURE, clamp(UV + vec2(0.0, reach.y), lo, hi)).a,
		texture(TEXTURE, clamp(UV - vec2(0.0, reach.y), lo, hi)).a));
	float edge = clamp(neighbor - body.a, 0.0, 1.0) * tier_edge.a;
	vec3 c = body.rgb;
	float hi_c = max(c.r, max(c.g, c.b));
	float lo_c = min(c.r, min(c.g, c.b));
	float sat = hi_c > 0.000001 ? (hi_c - lo_c) / hi_c : 0.0;
	float grade = hostile_grade * (1.0 - smoothstep(grade_sat_low, grade_sat_high, sat));
	c *= mix(vec3(1.0), hostile_hue, grade);
	float luma = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0001);
	c = min(c * (pow(luma, tone_gamma) / luma), vec3(1.0));
	COLOR = vec4(mix(tier_edge.rgb, c * vertex_tint.rgb, body.a),
		max(body.a, edge) * vertex_tint.a);
}
