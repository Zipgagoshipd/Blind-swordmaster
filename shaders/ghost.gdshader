// 주인공과 잔상: 먹선(밝은 픽셀)은 제 색으로 또렷하게, 안쪽 면은 같은 색을 어둡게 눌러 꽉 찬 실루엣으로.
// 색과 진하기는 self_modulate 로 받는다. crumble 을 켜면 진하기가 낮아질수록(잔상이 사라질수록)
// 한꺼번에 흐려지지 않고 군데군데 먼저 끊긴다.
shader_type canvas_item;

uniform float solid = 0.85;      // 안쪽 면 불투명도
uniform float fill_dark = 0.14;  // 안쪽 면 밝기 (선 색에 곱함)
uniform float crumble = 0.0;     // 1 이면 옅어질 때 낟알처럼 끊긴다

varying vec4 tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.3333));
	float line = smoothstep(0.32, 0.9, lum);
	vec3 col = tint.rgb * mix(fill_dark + lum * 0.55, 1.0, line);
	float a = c.a * mix(solid, 1.0, line) * tint.a;
	if (crumble > 0.0) {
		float n = hash(floor(UV / TEXTURE_PIXEL_SIZE));
		a *= mix(1.0, smoothstep(n * 0.75 - 0.05, n * 0.75 + 0.05, tint.a), crumble);
	}
	COLOR = vec4(col, a);
}
