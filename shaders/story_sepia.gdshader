// 지난 일을 떠올리는 장면: 화면 색을 바랜 갈색으로 바꾸고 가장자리를 어둡게 누른다.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 sep = vec3(l * 1.08 + 0.05, l * 0.92 + 0.02, l * 0.70);
	vec2 d = SCREEN_UV - 0.5;
	float vignette = 1.0 - smoothstep(0.28, 0.78, length(d * vec2(1.25, 1.0)));
	vec3 aged = sep * mix(0.55, 1.0, vignette);
	COLOR = vec4(mix(c, aged, amount), 1.0);
}
