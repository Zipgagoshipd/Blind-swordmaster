// 이야기 장면에서 게임 속 회색조 그림(먹선)을 천연색으로 칠한다.
// 밝기로 부위를 가른다: 가장 밝은 바깥 윤곽, 그다음 안쪽 선, 나머지 면은 어두운 몸빛에서 밝은 몸빛까지.
shader_type canvas_item;

uniform vec4 body_dark : source_color = vec4(0.30, 0.10, 0.10, 1.0);
uniform vec4 body_light : source_color = vec4(0.80, 0.40, 0.30, 1.0);
uniform vec4 inner_line : source_color = vec4(0.20, 0.06, 0.06, 1.0);
uniform vec4 outline : source_color = vec4(0.08, 0.02, 0.03, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = c.r;
	vec3 col;
	if (l > 0.9) {
		col = outline.rgb;
	} else if (l > 0.5) {
		col = inner_line.rgb;
	} else {
		col = mix(body_dark.rgb, body_light.rgb, smoothstep(0.04, 0.45, l));
	}
	COLOR = vec4(col * tint.rgb, c.a * tint.a);
}
