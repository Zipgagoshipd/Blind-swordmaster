// 잔상과 주인공의 희미한 모습: 먹선(밝은 픽셀)은 진하게, 안쪽 면은 옅게.
// 색과 투명도는 self_modulate 로 받는다.
shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.3333));
	float a = c.a * (0.14 + 0.86 * lum);
	COLOR = vec4(tint.rgb, a * tint.a);
}
