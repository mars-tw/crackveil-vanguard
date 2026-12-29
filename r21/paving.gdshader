shader_type canvas_item;
// 每格的真實顏色、裂縫及輪廓來自圖集。淡掉去背殘霧及切片接縫，露出原路面。
void fragment() {
	float opacity = texture(TEXTURE, UV).a;
	vec2 local_uv = fract(UV * vec2(3.0, 4.0));
	vec2 margin = min(local_uv, 1.0 - local_uv);
	COLOR.a *= smoothstep(0.32, 0.88, opacity)
		* smoothstep(0.01, 0.19, margin.x)
		* smoothstep(0.01, 0.15, margin.y);
}
