shader_type canvas_item;
// 使用原有冷卻遮罩的透明通道，保留圖示原本的色彩。
uniform sampler2D mask_tex : filter_linear, repeat_disable;
void fragment() {
	COLOR.a *= smoothstep(0.03,0.70,texture(mask_tex,UV).a);
}
