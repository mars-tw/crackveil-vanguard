shader_type canvas_item;
render_mode blend_mix;
uniform float power = 0.0;
// 刀光帶：圖本身就有光絲和收邊，這裡只乘強度。
uniform vec3 tone = vec3(0.86, 0.93, 1.0);
varying vec4 v;
void vertex() { v = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, clamp(UV, vec2(0.002, 0.004), vec2(0.998, 0.996)));
	float falloff = v.a * (1.0 - smoothstep(0.90, 1.0, UV.x));
	float intensity = max(t.r,max(t.g,t.b));
	vec3 pigment = tone * (0.72 + 0.43 * intensity);
	float density = min(0.92, 1.82 * sqrt(intensity) * falloff) * (0.56 + 0.44 * intensity);
	COLOR = vec4(pigment, density * (power > 0.0 ? min(1.0,power) : 0.78));
}
