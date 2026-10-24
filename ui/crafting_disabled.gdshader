// A disabled Crafting Journal icon: grayscale (luma) at 0.32 of its alpha.
shader_type canvas_item;

void fragment() {
	vec4 color = texture(TEXTURE, UV);
	float luma = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(luma), color.a * 0.32);
}
