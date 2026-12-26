shader_type canvas_item;

// Composite the IMG texture over the current, unflipped body cel. Sample
// the actual character at the same point for coverage and local lighting.
#include "res://scripts/shaders/pose_uv.gdshaderinc"
uniform vec2 base_uv;
uniform vec2 axis_x;
uniform vec2 axis_y;
uniform float detail_level = 3.3;
uniform float wrap_strength = 0.90;
uniform float hand_radius = 0.0;
varying vec2 body_uv;
varying vec4 tint;

void vertex() {
	body_uv = base_uv + axis_x * VERTEX.x + axis_y * VERTEX.y;
	tint = COLOR;
}

void fragment() {
	vec4 cloth = body_at(body_uv);
	// Match the texel density of the pose cel. Filter only the atlas itself,
	// never the background behind the player.
	vec2 span = TEXTURE_PIXEL_SIZE * exp2(detail_level) * 0.46;
	vec4 equipment = textureLod(TEXTURE, UV, detail_level) * 0.28;
	equipment += 0.18 * (textureLod(TEXTURE, UV + span, detail_level)
		+ textureLod(TEXTURE, UV - span, detail_level)
		+ textureLod(TEXTURE, UV + vec2(span.x,-span.y), detail_level)
		+ textureLod(TEXTURE, UV + vec2(-span.x,span.y), detail_level));
	float light = dot(cloth.rgb, vec3(0.299, 0.587, 0.114));
	vec3 reflected = mix(equipment.rgb * (0.57 + light * 0.76), cloth.rgb, 0.17);
	float coverage = mix(1.0, cloth.a, wrap_strength);
	if (hand_radius > 0.0) {
		// Use the actual fingers of the source pose as a foreground layer.
		// A gauntlet, if equipped, is drawn above the hilt in its own pass.
		vec2 grip = (body_uv - base_uv) * vec2(textureSize(body_sheet,0));
		float at_grip = 1.0 - smoothstep(hand_radius * 0.62, hand_radius, length(grip));
		coverage *= 1.0 - at_grip * cloth.a;
	}
	COLOR = vec4(mix(equipment.rgb, reflected, wrap_strength),
		equipment.a * coverage) * tint;
}
