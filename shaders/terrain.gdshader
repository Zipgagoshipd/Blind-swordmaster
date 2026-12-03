// 땅과 발판. 타일을 깔지 않고 칸 지도(cells)를 읽어 픽셀마다 그린다.
// 밝기가 곧 먹선의 진하기다 (vision_mask 가 그 밝기에 소리 색을 입힌다).
//   공기와 맞닿은 면: 붓으로 그은 선. 윗면은 굵고, 옆면은 흔들리고, 천장은 가늘다. 볼록한 모서리는 둥글게.
//   선 바로 안쪽: 옅은 먹 번짐과 테마의 결(흙켜, 돌담, 다듬은 돌, 널빤지). 깊이 들어갈수록 까맣다.
//   장식: ground_<테마>.png 의 그림을 면을 따라 띄엄띄엄 붙인다.
//     0행 윗면 위(풀, 돌), 1행 윗면 속(뿌리, 묻힌 돌), 2행 천장 아래(늘어진 뿌리, 거미줄),
//     3행 발판(외톨이, 왼끝, 가운데 둘, 오른끝)
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D cells : filter_nearest, repeat_disable;  // r: 땅, g: 발판
uniform sampler2D bits : filter_nearest, repeat_disable;   // 장식 그림 (16x16 칸, 8열 4행)
uniform vec2 grid_size = vec2(1.0);
uniform int theme = 0;                        // 0 대숲, 1 마을, 2 절, 3 종루
uniform vec3 density = vec3(0.6, 0.5, 0.4);   // 장식 빈도: 윗면 위, 윗면 속, 천장 아래
uniform float corner = 3.0;                   // 볼록한 모서리를 깎는 반지름 (픽셀)
uniform float rough = 1.0;                    // 붓선이 흔들리는 정도 (흙 1, 다듬은 돌과 나무는 작게)

const float CELL = 16.0;
const float BASE = 0.045;    // 땅속 바탕 밝기 (큰 소리에 덩어리가 아주 희미하게 보일 만큼)

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// 사인 없이 섞는 해시 (큰 좌표에서도 무늬가 깨지지 않게)
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 한 줄로 이어지는 부드러운 잡음 (붓 굵기, 결이 끊기는 자리)
float noise1(float x) {
	float i = floor(x);
	float f = x - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(vec2(i, 3.7)), hash(vec2(i + 1.0, 3.7)), f);
}

// 맵 좌우와 아래 바깥은 땅, 위쪽 바깥은 첫 줄을 이어 본다 (level_builder 의 충돌과 같게)
bool solid(ivec2 c) {
	if (c.x < 0 || c.x >= int(grid_size.x) || c.y >= int(grid_size.y)) {
		return true;
	}
	return texelFetch(cells, ivec2(c.x, max(c.y, 0)), 0).r > 0.5;
}

bool plank(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= int(grid_size.x) || c.y >= int(grid_size.y)) {
		return false;
	}
	return texelFetch(cells, c, 0).g > 0.5;
}

// 장식 그림 한 픽셀 (투명하면 -1)
float bit(int row, int index, vec2 q) {
	if (q.x < 0.0 || q.y < 0.0 || q.x >= CELL || q.y >= CELL) {
		return -1.0;
	}
	vec4 t = texelFetch(bits, ivec2(index * 16 + int(q.x), row * 16 + int(q.y)), 0);
	return t.a > 0.5 ? t.r : -1.0;
}

// 면을 따라 붙이는 장식. 땅 칸 ground_y 와 그 위(또는 아래) 공기 칸 air_y 가 이루는 면에,
// 칸마다 확률 dens 로 하나씩, 가로 자리와 좌우 뒤집기는 칸마다 정해진 무작위로.
// 그림이 걸치는 두 칸이 모두 같은 면일 때만 붙인다 (턱 끝에서 허공에 뜨지 않게).
float stamp(int row, vec2 pc, int cx, int ground_y, int air_y, float dens, float qy) {
	float best = -1.0;
	for (int k = 0; k < 2; k++) {
		int x = cx - k;
		if (!solid(ivec2(x, ground_y)) || solid(ivec2(x, air_y)) || plank(ivec2(x, air_y))
				|| !solid(ivec2(x + 1, ground_y)) || solid(ivec2(x + 1, air_y))) {
			continue;
		}
		vec2 key = vec2(float(x), float(ground_y) + float(row) * 977.0);
		if (hash(key) >= dens) {
			continue;
		}
		float qx = pc.x - (float(x) * CELL + floor(hash(key + 7.0) * CELL));
		if (qx < 0.0 || qx >= CELL) {
			continue;
		}
		if (hash(key + 21.0) < 0.5) {
			qx = CELL - 0.001 - qx;
		}
		int index = min(int(hash(key + 13.0) * 8.0), 7);
		best = max(best, bit(row, index, vec2(qx, qy)));
	}
	return best;
}

// 볼록한 모서리 둥글리기: 모서리 부채꼴까지의 거리 (깎여 나간 자리면 음수, 모서리 밖이면 큰 값)
float corner_dist(vec2 local, ivec2 c) {
	bool up = !solid(c + ivec2(0, -1));
	bool dn = !solid(c + ivec2(0, 1));
	bool lf = !solid(c + ivec2(-1, 0));
	bool rt = !solid(c + ivec2(1, 0));
	float r = corner;
	float d = 99.0;
	if (up && lf && local.x < r && local.y < r) {
		d = r - length(local - vec2(r, r));
	}
	if (up && rt && local.x > CELL - r && local.y < r) {
		d = r - length(local - vec2(CELL - r, r));
	}
	// 아래쪽 모서리는 조금 덜 깎는다
	float r2 = max(corner - 1.0, 0.0);
	if (dn && lf && local.x < r2 && local.y > CELL - r2) {
		d = r2 - length(local - vec2(r2, CELL - r2));
	}
	if (dn && rt && local.x > CELL - r2 && local.y > CELL - r2) {
		d = r2 - length(local - vec2(CELL - r2, CELL - r2));
	}
	return d;
}

// ---------------------------------------------------------------- 테마의 결 (밝기 0..1)

// 대숲 흙: 굽이치며 띄엄띄엄 끊긴 흙켜
float soil(vec2 p) {
	float y = p.y + floor(noise1(p.x * 0.05 + 3.0) * 2.0);
	float row = floor(y / 5.0);
	if (y - row * 5.0 >= 1.0) {
		return 0.0;
	}
	return step(0.6, noise1(p.x * 0.17 + row * 7.31)) * 0.24;
}

// 마을 돌담: 납작한 막돌을 쌓은 결. 돌 테두리는 선, 돌 윗면은 살짝 밝게.
float fieldstone(vec2 p) {
	vec2 g = vec2(9.0, 6.0);
	vec2 gc = floor(p / g);
	float f1 = 99.0;
	float f2 = 99.0;
	vec2 c1 = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 k = gc + vec2(float(i), float(j));
			vec2 pt = (k + 0.2 + 0.6 * vec2(hash(k), hash(k + 19.0))) * g;
			float dd = length((p - pt) * vec2(0.75, 1.0));
			if (dd < f1) {
				f2 = f1;
				f1 = dd;
				c1 = pt;
			} else if (dd < f2) {
				f2 = dd;
			}
		}
	}
	if (f2 - f1 < 1.1) {
		return 0.27;
	}
	return p.y < c1.y - 1.0 ? 0.15 : 0.07;
}

// 절의 다듬은 돌: 엇갈려 쌓은 큰 돌. 이음매는 선, 윗모서리에 빛, 몇 개는 금이 갔다.
float blocks(vec2 p) {
	float row = floor(p.y / 8.0);
	float ly = p.y - row * 8.0;
	float shift = mod(row, 2.0) * 9.0;
	float bx = floor((p.x + shift) / 18.0);
	float lx = p.x + shift - bx * 18.0;
	if (ly < 1.0 || lx < 1.0) {
		return 0.32;
	}
	float h = hash(vec2(bx, row));
	float face = 0.06 + h * 0.04;
	if (ly < 2.0) {
		face = 0.19;
	} else if (lx < 2.0) {
		face = 0.13;
	}
	if (h > 0.8 && ly > 2.0) {
		float x0 = 4.0 + floor(hash(vec2(bx, row + 3.0)) * 9.0);
		float lean = h > 0.9 ? 1.0 : -1.0;
		float cx = x0 + floor((ly - 2.0) * 0.7) * lean + step(5.0, ly) * -lean * 2.0;
		if (abs(lx - 0.5 - cx) < 0.5) {
			face = 0.3;
		}
	}
	return face;
}

// 종루의 나무: 가로 널빤지와 띄엄띄엄 세운 기둥, 널 끝의 못, 길게 끊긴 나뭇결
float planks(vec2 p) {
	float post = mod(p.x + 40.0, 112.0);
	if (post < 7.0) {
		if (post < 1.0 || post > 6.0) {
			return 0.3;
		}
		return 0.09 + step(0.6, noise1(p.y * 0.2 + floor(p.x) * 3.1)) * 0.09;
	}
	float row = floor(p.y / 4.0);
	float ly = p.y - row * 4.0;
	float shift = floor(hash(vec2(row, 50.0)) * 32.0);
	float bx = floor((p.x + shift) / 32.0);
	float lx = p.x + shift - bx * 32.0;
	if (ly < 1.0) {
		return 0.28;
	}
	if (lx < 1.0) {
		return 0.24;
	}
	if (ly > 1.0 && ly < 2.0 && ((lx > 2.0 && lx < 3.0) || (lx > 29.0 && lx < 30.0))) {
		return 0.55;
	}
	float grain = step(0.62, noise1(p.x * 0.12 + row * 11.0)) * step(2.0, ly) * step(ly, 3.0);
	return 0.07 + grain * 0.1;
}

float pattern(vec2 p) {
	if (theme == 0) {
		return soil(p);
	}
	if (theme == 1) {
		return fieldstone(p);
	}
	if (theme == 2) {
		return blocks(p);
	}
	return planks(p);
}

// ---------------------------------------------------------------- 땅과 공기

// 땅 픽셀 하나의 밝기 (깎여서 공기가 되면 -1)
float ground(vec2 pc, ivec2 c, vec2 local) {
	// 가장 가까운 공기까지의 거리와 그쪽 방향 (둘레 5x5 칸)
	float d = 40.0;
	vec2 dir = vec2(0.0, -1.0);
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			ivec2 n = c + ivec2(i, j);
			if (solid(n)) {
				continue;
			}
			vec2 lo = vec2(n) * CELL;
			vec2 q = clamp(pc, lo, lo + CELL);
			float dd = distance(pc, q);
			if (dd < d) {
				d = dd;
				dir = (q - pc) / max(dd, 0.001);
			}
		}
	}
	float cut = corner_dist(local, c);
	if (cut < 0.0) {
		return -1.0;
	}
	d = min(d, cut);

	float top = clamp(-dir.y, 0.0, 1.0);     // 하늘을 보는 면
	float under = clamp(dir.y, 0.0, 1.0);    // 천장
	float along = abs(dir.y) > abs(dir.x) ? pc.x : pc.y;
	float wob = noise1(along * 0.23 + float(theme) * 31.0);
	// 옆면과 천장은 군데군데 한 픽셀 패여 거칠다
	float erode = (1.0 - top) * step(0.64, noise1(along * 0.41 + 7.0)) * step(0.5, rough);
	if (d < erode) {
		return -1.0;
	}
	d -= erode;

	// 붓선 굵기: 윗면 2~3, 옆면 1~2, 천장 1
	float w_side = 1.0 + step(0.5, wob * rough + (1.0 - rough) * 0.2);
	float w_top = 2.0 + step(0.7, wob) * step(0.5, rough);
	float w = mix(mix(w_side, w_top, step(0.5, top)), 1.0, step(0.5, under));
	if (d < w) {
		float lum = mix(0.84, 1.0, top) * mix(1.0, 0.74, under);
		if (w > 1.5 && d > w - 1.0) {
			lum *= 0.82;   // 굵은 선의 안쪽 가장자리는 살짝 옅게
		}
		return lum;
	}

	float depth = d - w;
	float lum = exp(-depth / mix(2.2, 3.4, top)) * mix(0.2, 0.36, top);   // 먹 번짐
	// 땅속 결: 겉 가까이는 또렷하고 깊어질수록 옅어지지만 다 사라지지는 않는다
	lum = max(lum, pattern(pc) * mix(0.45, 1.0, exp(-depth / 8.0)));
	// 윗면 바로 아래에 묻힌 장식 (뿌리, 돌)
	if (!solid(c + ivec2(0, -1))) {
		float s = stamp(1, pc, c.x, c.y, c.y - 1, density.y, local.y - 0.5);
		if (s >= 0.0) {
			lum = s;
		}
	}
	return max(lum, BASE);
}

// 공기 픽셀: 발판, 윗면 위 장식, 천장 아래 장식 (아무것도 없으면 -1)
float air(vec2 pc, ivec2 c, vec2 local) {
	if (plank(c)) {
		bool l = plank(c - ivec2(1, 0));
		bool r = plank(c + ivec2(1, 0));
		int index = 2 + int(hash(vec2(c)) * 2.0);
		if (!l && !r) {
			index = 0;
		} else if (!l) {
			index = 1;
		} else if (!r) {
			index = 4;
		}
		float v = bit(3, index, local - 0.5);
		if (v >= 0.0) {
			return v;
		}
	}
	if (solid(c + ivec2(0, 1))) {
		float v = stamp(0, pc, c.x, c.y + 1, c.y, density.x, local.y - 0.5);
		if (v >= 0.0) {
			return v;
		}
	}
	if (solid(c - ivec2(0, 1))) {
		float v = stamp(2, pc, c.x, c.y - 1, c.y, density.z, local.y - 0.5);
		if (v >= 0.0) {
			return v;
		}
	}
	return -1.0;
}

void fragment() {
	vec2 pc = floor(world) + 0.5;
	ivec2 c = ivec2(floor(pc / CELL));
	vec2 local = pc - vec2(c) * CELL;
	float lum = solid(c) ? ground(pc, c, local) : air(pc, c, local);
	COLOR = lum < 0.0 ? vec4(0.0) : vec4(vec3(lum), 1.0);
}
