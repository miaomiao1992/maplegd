// A grayed key slot icon (a Jump copy, an empty chair or emotion item): its luma, opaque, cut to 4 bits a channel
// like the client's A4R4G4B4 canvas copy (live: the pink Jump's 153 / 29 / 114 show as 153 / 17 / 102).
shader_type canvas_item;

void fragment() {
	vec4 color = texture(TEXTURE, UV);
	float luma = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(floor(luma * 15.0 + 0.001) / 15.0), color.a);
}
