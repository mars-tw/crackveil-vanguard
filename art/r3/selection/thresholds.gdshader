shader_type canvas_item;
render_mode unshaded;

// 三幅圖共用一張原畫。依選關面板左緣調整裁切，畫面右側以同景暗部承接選單。
uniform float slot = 0.0;
uniform vec2 screen_px = vec2(1280.0, 720.0);
uniform float stage_width = 518.0;

void fragment() {
	vec2 px = UV * screen_px;
	float side = max(screen_px.y, stage_width + 48.0);
	float width = mix(stage_width + 48.0, side, 0.53);
	vec2 p = vec2((px.x - stage_width * 0.5) / width + 0.5,
			(px.y - screen_px.y * 0.8) / side + 0.8);
	vec2 safe = clamp(p, vec2(0.005), vec2(0.995));
	vec3 scene = texture(TEXTURE, vec2((slot + safe.x) / 3.0, safe.y)).rgb;
	float edge = 1.0 - smoothstep(stage_width - 58.0, stage_width + 26.0, px.x);
	float floor_light = 1.0 - smoothstep(0.80, 1.0, UV.y) * 0.7;
	COLOR = vec4(mix(vec3(0.019, 0.026, 0.045), scene, edge * floor_light), 1.0);
}
