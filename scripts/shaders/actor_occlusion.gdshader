shader_type canvas_item;
#include "res://scripts/shaders/pose_uv.gdshaderinc"

varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	COLOR = body_at(UV)*tint;
}
