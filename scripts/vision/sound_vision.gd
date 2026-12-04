class_name SoundVision
extends Node2D
## 소리 시야. 이 게임의 전부.
## 소리가 나면 그 칸에서 음파가 격자를 따라 퍼지고, 지나간 칸의 윤곽만 밝아졌다가 꺼진다.
## 칸마다 채널별 "밝아진 때"(RGBAF)와 "세기"(RGBA8)를 Image 에 적어 두면
## 화면 셰이더(shaders/vision_mask.gdshader)가 그 값으로 월드를 가리고 윤곽 색을 정한다.
## 채널 0~3 은 이미지 a, 4~7 은 이미지 b 의 r,g,b,a 에 들어간다.

enum Ch { P1, P2, ENEMY, ENV, FAKE1, FAKE2 }

## 팔레트 (전체 12색 이내)
const COL_P1 := Color("bfe3ff")      # 1P 청백
const COL_P2 := Color("c9a6f2")      # 2P 연보라
const COL_ENEMY := Color("ff5a2e")   # 적 주홍
const COL_ENV := Color("f0a830")     # 환경 호박
const COL_FAKE1 := Color("9fd0e6")   # 1P 흉내 (살짝 다른 청백)
const COL_FAKE2 := Color("b493e6")   # 2P 흉내 (살짝 다른 연보라)
const COL_FLASH := Color("eef2f4")   # 큰 소리 섬광
const COL_PURIFY := Color("78d8a0")  # 정화로 드러난 가짜

const WAVE_SPEED := 30.0   ## 초당 퍼지는 칸
const BASE_FADE := 1.3     ## 윤곽이 꺼지는 데 걸리는 시간 (초)
const VIEW_MARGIN := 32.0
const FLASH_FALL := 2.0    ## 섬광이 줄어드는 빠르기
const MAX_RINGS := 16      ## 셰이더에 넘기는 고리 수 (vision_mask.gdshader 와 같아야 함)
const RING_LAG := 0.93     ## 고리가 격자 음파보다 살짝 늦게 퍼져야 칸 밝기에 잘리지 않는다

static var current: SoundVision

var map: LevelMap
var now := 1.0             ## 음파 시계. 0은 '밝아진 적 없음'이라 1에서 시작한다.
var flash := 0.0           ## 큰 소리 섬광 0..1
var deaf := 0.0            ## 귀 먹먹함 0..1 (클수록 음파가 작게 퍼진다)
var ambient := 0.0         ## 바탕 밝기 (비 오는 날)
var masking := 0.0         ## 빗소리가 적 발소리를 덮는 정도 0..1
var fade_time := BASE_FADE   ## 윤곽이 꺼지는 시간. 설정의 "잔상 길게"를 따르고, 마지막 종소리처럼 정해 둘 수도 있다.
var _fade_fixed := false
var waves: Array[SoundWave] = []
var listeners: Array[Node] = []   ## 음파가 닿으면 알려 줄 것들 (적, 함정)

var _img_time: Array[Image] = []
var _img_power: Array[Image] = []
var _tex_time: Array[ImageTexture] = []
var _tex_power: Array[ImageTexture] = []
var _dirty: Array[bool] = [false, false]
var _deaf_left := 0.0
var _deaf_total := 1.0
var _purify_center := Vector2.ZERO
var _purify_radius := 0.0
var _purify_left := 0.0
var _purify_total := 1.0
var _rings := PackedVector4Array()
var _ring_ch := PackedFloat32Array()

@onready var mask: VisionMask = $Mask
@onready var ghosts: GhostLayer = $Ghosts


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	Settings.changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if current == self:
		current = null
	Sfx.set_deaf(0.0)


func setup(level: LevelMap) -> void:
	map = level
	_img_time.clear()
	_img_power.clear()
	_tex_time.clear()
	_tex_power.clear()
	for k in 2:
		var it := Image.create_empty(map.width, map.height, false, Image.FORMAT_RGBAF)
		var ip := Image.create_empty(map.width, map.height, false, Image.FORMAT_RGBA8)
		_img_time.append(it)
		_img_power.append(ip)
		_tex_time.append(ImageTexture.create_from_image(it))
		_tex_power.append(ImageTexture.create_from_image(ip))
	_on_settings_changed()
	var mat := mask.material as ShaderMaterial
	mat.set_shader_parameter("time_a", _tex_time[0])
	mat.set_shader_parameter("time_b", _tex_time[1])
	mat.set_shader_parameter("power_a", _tex_power[0])
	mat.set_shader_parameter("power_b", _tex_power[1])
	mat.set_shader_parameter("grid_size", Vector2(map.width, map.height))
	mat.set_shader_parameter("cell_px", float(LevelMap.TILE))
	mat.set_shader_parameter("col_p1", COL_P1)
	mat.set_shader_parameter("col_p2", COL_P2)
	mat.set_shader_parameter("col_enemy", COL_ENEMY)
	mat.set_shader_parameter("col_env", COL_ENV)
	mat.set_shader_parameter("col_fake1", COL_FAKE1)
	mat.set_shader_parameter("col_fake2", COL_FAKE2)
	mat.set_shader_parameter("col_flash", COL_FLASH)
	mat.set_shader_parameter("col_purify", COL_PURIFY)
	mat.set_shader_parameter("solid_tex", _make_solid_texture())
	_rings.resize(MAX_RINGS)
	_ring_ch.resize(MAX_RINGS)


## 잔상 길이를 정해 둔다 (마지막 종소리). 그 뒤로는 설정을 바꿔도 따르지 않는다.
func set_fade_time(seconds: float) -> void:
	fade_time = seconds
	_fade_fixed = true


func _on_settings_changed() -> void:
	if not _fade_fixed:
		fade_time = BASE_FADE * lerpf(1.0, Settings.afterimage_scale(), 0.35)


## 벽 칸 표시 (소리 고리를 벽 속에 그리지 않으려고)
func _make_solid_texture() -> ImageTexture:
	var img := Image.create_empty(map.width, map.height, false, Image.FORMAT_R8)
	for y in map.height:
		for x in map.width:
			if map.is_solid(x, y):
				img.set_pixel(x, y, Color(1, 0, 0))
	return ImageTexture.create_from_image(img)


static func channel_color(ch: int) -> Color:
	match ch:
		Ch.P1:
			return COL_P1
		Ch.P2:
			return COL_P2
		Ch.ENEMY:
			return COL_ENEMY
		Ch.ENV:
			return COL_ENV
		Ch.FAKE1:
			return COL_FAKE1
		Ch.FAKE2:
			return COL_FAKE2
	return COL_FLASH


# ---------------------------------------------------------------- 소리 내기

## 소리 하나를 낸다. radius 는 칸 수, hear 는 적이 듣는 크기(0이면 못 듣는다).
func emit(world_pos: Vector2, ch: int, radius_cells: float, strength := 1.0, hear := 0.0,
		source: Object = null, reveals_hidden := false) -> SoundWave:
	if map == null:
		return null
	var cell := map.cell_of(world_pos)
	# 벽 속에서 난 소리는 바로 위 빈 칸에서 시작한다
	for i in 3:
		if not map.is_solid(cell.x, cell.y):
			break
		cell.y -= 1
	if not map.in_bounds(cell) or map.is_solid(cell.x, cell.y):
		return null
	var r := radius_cells * deaf_scale()
	if r < 0.6:
		return null
	var w := SoundWave.new(map, cell, ch, r, strength)
	w.origin_px = world_pos
	w.hear = hear * deaf_scale()
	w.source = source
	w.reveals_hidden = reveals_hidden
	w.speed = WAVE_SPEED
	waves.append(w)
	return w


## 천둥, 북, 대왕 요괴의 호령처럼 아주 큰 소리: 순간 모든 것이 하얗게 드러났다가 귀가 먹먹해진다.
func big_sound(strength := 1.0, deaf_seconds := 2.5) -> void:
	flash = maxf(flash, strength)
	if deaf_seconds >= _deaf_left:
		_deaf_left = deaf_seconds
		_deaf_total = deaf_seconds
	for l in listeners:
		if is_instance_valid(l) and l.has_method("on_flash") and _on_screen((l as Node2D).global_position):
			l.call("on_flash", strength)
	Sfx.ring_ears(strength * 0.8)
	Fx.chroma(strength * 0.45)


## 무녀의 정화: 근처의 가짜 음파를 잠깐 다른 색으로 드러낸다.
func purify(center: Vector2, radius_px: float, seconds: float) -> void:
	_purify_center = center
	_purify_radius = radius_px
	_purify_left = seconds
	_purify_total = seconds


func is_purified(world_pos: Vector2) -> bool:
	return _purify_left > 0.0 and world_pos.distance_to(_purify_center) <= _purify_radius


## 먹먹할수록 음파가 작게만 퍼진다.
func deaf_scale() -> float:
	return 1.0 - 0.7 * deaf


func add_listener(n: Node) -> void:
	if not listeners.has(n):
		listeners.append(n)


func remove_listener(n: Node) -> void:
	listeners.erase(n)


# ---------------------------------------------------------------- 칸 밝히기

## 음파가 칸에 닿았을 때. 지금 남은 밝기보다 세면 새로 적는다.
func light_cell(x: int, y: int, ch: int, strength: float) -> void:
	if x < 0 or y < 0 or x >= map.width or y >= map.height:
		return
	var k := ch >> 2
	var comp := ch & 3
	var ct := _img_time[k].get_pixel(x, y)
	var cp := _img_power[k].get_pixel(x, y)
	var remaining := _base_light(ct[comp], cp[comp])
	if strength < remaining:
		return
	ct[comp] = now
	cp[comp] = clampf(strength, 0.0, 1.0)
	_img_time[k].set_pixel(x, y, ct)
	_img_power[k].set_pixel(x, y, cp)
	_dirty[k] = true


## 셰이더와 같은 식: 서서히 꺼지는 밝기 + 닿는 순간의 번쩍임
func cell_light(t: float, p: float) -> float:
	if t <= 0.0 or p <= 0.0:
		return 0.0
	var age := now - t
	if age < 0.0:
		return 0.0
	var k := clampf(1.0 - age / fade_time, 0.0, 1.0)
	return p * (k * k * (3.0 - 2.0 * k) * 0.85 + exp(-age * 9.0) * 0.6)


func _base_light(t: float, p: float) -> float:
	if t <= 0.0 or p <= 0.0:
		return 0.0
	return p * clampf(1.0 - (now - t) / fade_time, 0.0, 1.0)


## 그 자리가 지금 얼마나 밝은지 (모든 채널 중 가장 밝은 값 + 섬광)
func light_at(world_pos: Vector2) -> float:
	if map == null:
		return 0.0
	var c := map.cell_of(world_pos)
	if not map.in_bounds(c):
		return 0.0
	var best := 0.0
	for k in 2:
		var ct := _img_time[k].get_pixel(c.x, c.y)
		var cp := _img_power[k].get_pixel(c.x, c.y)
		for comp in 4:
			best = maxf(best, cell_light(ct[comp], cp[comp]))
	return best + flash + ambient


# ---------------------------------------------------------------- 매 프레임

func _process(delta: float) -> void:
	if map == null:
		return
	now += delta
	var i := 0
	while i < waves.size():
		var w := waves[i]
		w.advance(delta, self)
		_notify_listeners(w)
		if w.finished:
			waves.remove_at(i)
		else:
			i += 1
	_update_flash_and_deaf(delta)
	for k in 2:
		if _dirty[k]:
			_tex_time[k].update(_img_time[k])
			_tex_power[k].update(_img_power[k])
			_dirty[k] = false
	_update_mask()


## 음파가 적이나 함정에 닿으면 알려 준다 (한 음파에 한 번씩).
func _notify_listeners(w: SoundWave) -> void:
	# 소리를 낸 쪽이 사라졌으면 (2P 가 나감, 적이 죽음) 출처 없는 소리로 둔다
	if not is_instance_valid(w.source):
		w.source = null
	for l in listeners:
		if not is_instance_valid(l) or w.touched.has(l) or l == w.source:
			continue
		var cells: Array = l.call("listen_cells")
		for c in cells:
			var s := w.strength_if_reached(c)
			if s >= 0.0:
				w.touched[l] = true
				l.call("on_wave", w, s)
				break


func _update_flash_and_deaf(delta: float) -> void:
	flash = maxf(0.0, flash - delta * FLASH_FALL * maxf(flash, 0.35))
	if _deaf_left > 0.0:
		_deaf_left = maxf(0.0, _deaf_left - delta)
		# 처음 60% 동안은 꽉 막히고, 남은 시간 동안 서서히 돌아온다
		deaf = clampf(_deaf_left / (_deaf_total * 0.4), 0.0, 1.0)
		Sfx.set_deaf(deaf)
	elif deaf > 0.0:
		deaf = 0.0
		Sfx.set_deaf(0.0)
	_purify_left = maxf(0.0, _purify_left - delta)


func _update_mask() -> void:
	var vp := get_viewport()
	var top_left := vp.get_canvas_transform().affine_inverse() * Vector2.ZERO
	var view := vp.get_visible_rect().size
	mask.position = (top_left - Vector2(VIEW_MARGIN, VIEW_MARGIN)).floor()
	mask.resize_to(view + Vector2(VIEW_MARGIN, VIEW_MARGIN) * 2.0)
	var mat := mask.material as ShaderMaterial
	mat.set_shader_parameter("now", now)
	mat.set_shader_parameter("fade_time", fade_time)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("ambient", ambient)
	var amount := 0.0
	if _purify_left > 0.0:
		amount = clampf(_purify_left / minf(0.6, _purify_total), 0.0, 1.0)
	mat.set_shader_parameter("purify_amount", amount)
	mat.set_shader_parameter("purify_center", _purify_center)
	mat.set_shader_parameter("purify_radius", _purify_radius)
	_update_rings(mat)


## 가장 최근 음파들의 고리. 끝에 다다를수록 옅어진다. 작은 소리는 고리도 옅다.
func _update_rings(mat: ShaderMaterial) -> void:
	var n := 0
	var i := waves.size() - 1
	while i >= 0 and n < MAX_RINGS:
		var w := waves[i]
		i -= 1
		var max_px := w.radius * LevelMap.TILE
		var r := minf(w.age * w.speed * LevelMap.TILE * RING_LAG, max_px)
		var left := 1.0 - r / max_px
		if left <= 0.0:
			continue
		var alpha := w.power * pow(left, 0.6) * smoothstep(1.5, 12.0, w.radius) * 0.6
		_rings[n] = Vector4(w.origin_px.x, w.origin_px.y, r, alpha)
		_ring_ch[n] = float(w.channel)
		n += 1
	mat.set_shader_parameter("rings", _rings)
	mat.set_shader_parameter("ring_ch", _ring_ch)
	mat.set_shader_parameter("ring_count", n)


func _on_screen(world_pos: Vector2) -> bool:
	var vp := get_viewport()
	var top_left := vp.get_canvas_transform().affine_inverse() * Vector2.ZERO
	return Rect2(top_left - Vector2(24, 24), vp.get_visible_rect().size + Vector2(48, 48)).has_point(world_pos)
