// All coordinates are in the original orientation, including when the
// AnimatedSprite2D is mirrored. Bounds exclude the adjacent cel.
uniform sampler2D body_sheet : source_color, filter_linear, repeat_disable;
uniform sampler2D pose_uv : filter_nearest, repeat_disable;
uniform vec2 cell_min;
uniform vec2 cell_max;
uniform bool masked = false;

vec4 sample_layer(ivec2 index) {
	ivec2 low = ivec2(cell_min);
	if (any(lessThan(index, low)) || any(greaterThanEqual(index, ivec2(cell_max)))) {
		return vec4(0.0);
	}
	ivec4 lookup = ivec4(texelFetch(pose_uv,index-low,0)*255.0+0.5);
	if (lookup.x == 255) { return texelFetch(body_sheet,index,0); }
	if (lookup.x == 254) { return vec4(0.0); }
	vec4 a = texelFetch(body_sheet,low+lookup.xy,0);
	vec4 b = texelFetch(body_sheet,low+lookup.zw,0);
	vec2 span = vec2(lookup.zw-lookup.xy);
	float ratio = clamp(dot(vec2(index-low-lookup.xy),span)/max(1.0,dot(span,span)),0.0,1.0);
	return vec4(mix(a.rgb,b.rgb,ratio),min(a.a,b.a));
}

vec4 body_at(vec2 uv) {
	if (!masked) { return texture(body_sheet,uv); }
	// Filter after applying visibility, never bilinearly mix the old prop
	// back into a neighbouring visible texel at fractional viewport scale.
	vec2 pos = uv * vec2(textureSize(body_sheet,0)) - vec2(0.5);
	ivec2 cell = ivec2(floor(pos));
	vec2 f = fract(pos);
	vec4 a = sample_layer(cell);
	vec4 b = sample_layer(cell+ivec2(1,0));
	vec4 c = sample_layer(cell+ivec2(0,1));
	vec4 d = sample_layer(cell+ivec2(1,1));
	return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
