// 화면 마무리. 게임 화면 위, HUD 아래에 한 번 덮는다.
//   빛번짐: 밝은 먹선과 불꽃 둘레가 은은하게 번진다
//   색 갈라짐: 큰 소리와 받아치기 순간에만 가장자리 색이 살짝 갈라진다
//   가장자리 어둡게, 아주 옅은 필름 결
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float glow_strength = 0.75;
uniform float glow_threshold = 0.16;
uniform float vignette = 0.45;
uniform float aberration = 0.0;     // 0..1, 스크립트가 잠깐 올렸다가 줄인다
uniform float grain = 0.018;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 밝은 부분만 남긴 색
vec3 bright(vec2 uv) {
	vec3 c = texture(screen_tex, uv).rgb;
	float l = max(max(c.r, c.g), c.b);
	return c * smoothstep(glow_threshold, glow_threshold + 0.4, l);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec2 from_center = uv - 0.5;

	vec3 base;
	if (aberration > 0.002) {
		vec2 off = from_center * aberration * 0.018;
		base = vec3(texture(screen_tex, uv + off).r, texture(screen_tex, uv).g, texture(screen_tex, uv - off).b);
	} else {
		base = texture(screen_tex, uv).rgb;
	}

	// 네 겹 고리로 둘레를 훑어 밝은 빛을 모은다 (가까울수록 진하게)
	vec3 glow = vec3(0.0);
	float wsum = 0.0;
	for (int ring = 0; ring < 4; ring++) {
		float r = 1.5 + float(ring * ring) * 1.2 + float(ring);
		float w = 1.0 / (1.0 + float(ring) * 0.9);
		for (int k = 0; k < 8; k++) {
			float a = float(k) * 0.7853982 + float(ring) * 0.3927;
			glow += bright(uv + vec2(cos(a), sin(a)) * r * px) * w;
			wsum += w;
		}
	}
	glow /= wsum;
	vec3 col = base + glow * glow_strength;

	float d = length(from_center * vec2(1.0, 0.82));
	col *= 1.0 - vignette * smoothstep(0.28, 0.68, d);

	float n = hash(floor(FRAGCOORD.xy) + floor(TIME * 12.0) * 17.0) - 0.5;
	col += n * grain * (1.0 - clamp(dot(col, vec3(0.333)), 0.0, 1.0));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
