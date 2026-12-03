// 소리 시야 가림막.
// 아래에 그려진 월드(지형, 배경 소품)를 읽어 소리가 지나간 칸만 윤곽선 위주로 드러낸다.
// 칸 밝기는 채널별로 "밝아진 때"(time)와 "세기"(power) 텍스처에 들어 있다.
//   a: r=1P g=2P b=적 a=환경   b: r=1P흉내 g=2P흉내
// 퍼지는 고리 둘레는 물결처럼 화면이 살짝 휘고, 막 닿은 윤곽은 희게 번쩍였다가 제 색으로 가라앉는다.
// 꺼질 때는 한꺼번에 어두워지지 않고 먹이 마르듯 군데군데 먼저 끊긴다.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D time_a : filter_nearest, repeat_disable;
uniform sampler2D time_b : filter_nearest, repeat_disable;
uniform sampler2D power_a : filter_nearest, repeat_disable;
uniform sampler2D power_b : filter_nearest, repeat_disable;

uniform vec2 grid_size = vec2(1.0);
uniform float cell_px = 16.0;
uniform float now = 0.0;
uniform float fade_time = 1.3;

uniform vec4 col_p1 : source_color = vec4(0.75, 0.89, 1.0, 1.0);
uniform vec4 col_p2 : source_color = vec4(0.79, 0.65, 0.95, 1.0);
uniform vec4 col_enemy : source_color = vec4(1.0, 0.35, 0.18, 1.0);
uniform vec4 col_env : source_color = vec4(0.94, 0.66, 0.19, 1.0);
uniform vec4 col_fake1 : source_color = vec4(0.62, 0.82, 0.9, 1.0);
uniform vec4 col_fake2 : source_color = vec4(0.71, 0.58, 0.9, 1.0);
uniform vec4 col_flash : source_color = vec4(0.93, 0.95, 0.96, 1.0);
uniform vec4 col_purify : source_color = vec4(0.47, 0.85, 0.63, 1.0);

uniform float flash = 0.0;      // 큰 소리 섬광
uniform float ambient = 0.0;    // 빗소리 같은 바탕 밝기
uniform sampler2D solid_tex : filter_nearest, repeat_disable;  // 벽 칸 (고리는 벽 속에 안 그린다)
uniform vec4 rings[16];         // 퍼지는 고리: xy 근원(px), z 반지름(px), w 진하기
uniform float ring_ch[16];      // 고리의 채널
uniform int ring_count = 0;
uniform vec2 purify_center = vec2(0.0);
uniform float purify_radius = 0.0;
uniform float purify_amount = 0.0;

const float BEND = 1.6;          // 고리 둘레에서 화면이 휘는 정도 (픽셀)
const float TRAIL = 6.0;         // 고리 안쪽으로 번지는 빛 꼬리 길이 (픽셀)

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// 서서히 꺼지는 밝기 + 음파가 닿는 순간의 번쩍임 (sound_vision.gd 의 cell_light 와 같은 식)
float cell_light(float t, float p) {
	if (t <= 0.0 || p <= 0.0) {
		return 0.0;
	}
	float age = now - t;
	if (age < 0.0) {
		return 0.0;
	}
	float k = clamp(1.0 - age / fade_time, 0.0, 1.0);
	return p * (k * k * (3.0 - 2.0 * k) * 0.85 + exp(-age * 9.0) * 0.6);
}

// 남은 수명 0..1 (막 닿았으면 1)
float cell_life(float t, float p) {
	if (t <= 0.0 || p <= 0.0) {
		return 0.0;
	}
	return clamp(1.0 - (now - t) / fade_time, 0.0, 1.0);
}

// 막 닿은 정도 (닿는 순간 세기만큼, 0.1초쯤 뒤 거의 0)
float cell_fresh(float t, float p) {
	if (t <= 0.0 || p <= 0.0) {
		return 0.0;
	}
	float age = now - t;
	return age < 0.0 ? 0.0 : p * exp(-age * 16.0);
}

// 칸 하나: a, b 는 채널별 밝기, life 는 가장 오래 남을 채널의 수명, fresh 는 번쩍임
void fetch(ivec2 c, out vec4 a, out vec4 b, out float life, out float fresh) {
	a = vec4(0.0);
	b = vec4(0.0);
	life = 0.0;
	fresh = 0.0;
	if (c.x < 0 || c.y < 0 || c.x >= int(grid_size.x) || c.y >= int(grid_size.y)) {
		return;
	}
	vec4 ta = texelFetch(time_a, c, 0);
	vec4 tb = texelFetch(time_b, c, 0);
	vec4 pa = texelFetch(power_a, c, 0);
	vec4 pb = texelFetch(power_b, c, 0);
	a = vec4(cell_light(ta.r, pa.r), cell_light(ta.g, pa.g), cell_light(ta.b, pa.b), cell_light(ta.a, pa.a));
	b = vec4(cell_light(tb.r, pb.r), cell_light(tb.g, pb.g), 0.0, 0.0);
	life = max(max(max(cell_life(ta.r, pa.r), cell_life(ta.g, pa.g)), max(cell_life(ta.b, pa.b), cell_life(ta.a, pa.a))),
		max(cell_life(tb.r, pb.r), cell_life(tb.g, pb.g)));
	fresh = max(max(max(cell_fresh(ta.r, pa.r), cell_fresh(ta.g, pa.g)), max(cell_fresh(ta.b, pa.b), cell_fresh(ta.a, pa.a))),
		max(cell_fresh(tb.r, pb.r), cell_fresh(tb.g, pb.g)));
}

bool is_solid(vec2 p) {
	ivec2 c = ivec2(floor(p / cell_px));
	if (c.x < 0 || c.y < 0 || c.x >= int(grid_size.x) || c.y >= int(grid_size.y)) {
		return true;
	}
	return texelFetch(solid_tex, c, 0).r > 0.5;
}

vec3 ring_color(int ch, float pur) {
	if (ch == 0) return col_p1.rgb;
	if (ch == 1) return col_p2.rgb;
	if (ch == 2) return col_enemy.rgb;
	if (ch == 3) return col_env.rgb;
	if (ch == 4) return mix(col_fake1.rgb, col_purify.rgb, pur);
	return mix(col_fake2.rgb, col_purify.rgb, pur);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 부드러운 얼룩 무늬 (먹이 마르는 모양)
float blotch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// 이웃 네 칸을 섞어 칸 경계가 부드럽게 번지도록
	vec2 c = world_pos / cell_px - 0.5;
	vec2 base = floor(c);
	vec2 f = c - base;
	ivec2 i0 = ivec2(base);
	vec4 a00; vec4 b00; vec4 a10; vec4 b10; vec4 a01; vec4 b01; vec4 a11; vec4 b11;
	float l00; float l10; float l01; float l11;
	float f00; float f10; float f01; float f11;
	fetch(i0, a00, b00, l00, f00);
	fetch(i0 + ivec2(1, 0), a10, b10, l10, f10);
	fetch(i0 + ivec2(0, 1), a01, b01, l01, f01);
	fetch(i0 + ivec2(1, 1), a11, b11, l11, f11);
	vec4 la = mix(mix(a00, a10, f.x), mix(a01, a11, f.x), f.y);
	vec4 lb = mix(mix(b00, b10, f.x), mix(b01, b11, f.x), f.y);
	float life = mix(mix(l00, l10, f.x), mix(l01, l11, f.x), f.y);
	float fresh = mix(mix(f00, f10, f.x), mix(f01, f11, f.x), f.y);

	// 정화가 닿은 곳의 가짜 음파는 옥색으로 드러난다
	float pur = 0.0;
	if (purify_amount > 0.0) {
		pur = purify_amount * (1.0 - smoothstep(purify_radius * 0.8, purify_radius, distance(world_pos, purify_center)));
	}
	vec3 fake1 = mix(col_fake1.rgb, col_purify.rgb, pur);
	vec3 fake2 = mix(col_fake2.rgb, col_purify.rgb, pur);
	lb.rg *= 1.0 + pur * 0.6;

	// 퍼지는 고리: 둘레의 화면을 물결처럼 휘게 하고, 허공에는 붓으로 그은 듯한 선과 안쪽으로 번지는 빛을 남긴다
	bool air = !is_solid(world_pos);
	vec2 bend = vec2(0.0);
	vec3 ring_light = vec3(0.0);
	for (int i = 0; i < ring_count; i++) {
		vec4 r = rings[i];
		vec2 rel = world_pos - r.xy;
		float dist = length(rel);
		float d = dist - r.z;
		if (d > 3.0 || d < -TRAIL * 2.5) {
			continue;
		}
		int ch = int(ring_ch[i] + 0.5);
		float reach = ch < 4 ? la[ch] : lb[ch - 4];
		if (reach < 0.03) {
			continue;
		}
		vec2 dir = rel / max(dist, 0.001);
		bend += dir * (-d * exp(-d * d * 0.2)) * r.w * BEND;
		if (air) {
			float ang = atan(rel.y, rel.x);
			float brush = 0.35 + 0.65 * hash(vec2(floor(ang * r.z / 3.0), float(i) * 7.0 + floor(r.x)));
			float front = 1.0 - smoothstep(0.3, 1.5, abs(d));
			float trail = d < 0.0 ? exp(d / TRAIL) * 0.2 : 0.0;
			ring_light += ring_color(ch, pur) * (front * brush + trail) * r.w;
		}
	}

	vec4 world = texture(screen_tex, SCREEN_UV + bend * SCREEN_PIXEL_SIZE);
	// 먹선은 밝고 면은 어둡게 그려져 있으니 밝기가 곧 '선의 진하기'다
	float ink = dot(world.rgb, vec3(0.299, 0.587, 0.114));

	// 채널 색을 밝기로 가중 평균 (겹쳐도 색이 탁해지지 않게)
	float total = la.r + la.g + la.b + la.a + lb.r + lb.g;
	float peak = max(max(max(la.r, la.g), max(la.b, la.a)), max(lb.r, lb.g));
	vec3 col = vec3(0.0);
	if (total > 0.0001) {
		col = (la.r * col_p1.rgb + la.g * col_p2.rgb + la.b * col_enemy.rgb + la.a * col_env.rgb
			+ lb.r * fake1 + lb.g * fake2) / total;
	}
	float lit = min(peak, 1.45);
	col = mix(col, vec3(1.0), clamp(lit - 1.0, 0.0, 0.45)) * min(lit, 1.0);
	// 막 닿은 윤곽은 희게 번쩍인다
	col += col_flash.rgb * min(fresh, 1.0) * 0.55;

	// 수명이 다해 갈수록 얼룩진 자리부터 먼저 끊긴다
	float n = blotch(world_pos * 0.22) * 0.7 + hash(floor(world_pos)) * 0.3;
	float keep = smoothstep(n * 0.55 - 0.04, n * 0.55 + 0.06, life);

	// 종이 결: 같은 자리는 늘 같은 값이라 화면이 끓지 않는다
	float grain = 0.86 + 0.14 * hash(floor(world_pos));
	vec3 outc = col * ink * grain * keep;
	outc += ring_light;
	outc += col_flash.rgb * ink * flash;
	outc += col_env.rgb * ink * ambient * grain;
	COLOR = vec4(outc, 1.0);
}
