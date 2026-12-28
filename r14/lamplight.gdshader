shader_type canvas_item;
render_mode unshaded;
// 只調現成圖集的中間調，保持透明邊、陰影和金屬高光。
uniform float bounce : hint_range(0.0, 1.0) = 0.6;
void fragment() {
	vec3 c = COLOR.rgb;
	float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
	COLOR.rgb = min(vec3(1.0), c * (1.0 + bounce * (1.0 - y)));
}

