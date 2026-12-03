class_name RainLayer
extends Node2D
## 비: 화면 앞을 지나는 가는 빗줄기, 그리고 땅에 떨어지는 빗방울이 내는 작은 소리 빛.
## 화면 좌표로 그린다 (CanvasLayer 안에 둔다).

const DROPS := 90
const SPLASH_EVERY := 0.09
const STREAK := Color(SoundVision.COL_P1, 0.4)    ## 가까운 빗줄기 (팔레트 색에 투명도만)
const STREAK_FAR := Color(Color("7d7d8c"), 0.3)

var _drops: Array[Vector3] = []   ## x, y, 속도
var _splash := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in DROPS:
		_drops.append(Vector3(_rng.randf_range(0, 340), _rng.randf_range(0, 180), _rng.randf_range(260, 360)))


func _process(delta: float) -> void:
	for i in _drops.size():
		var d := _drops[i]
		d.y += d.z * delta
		d.x -= d.z * 0.18 * delta
		if d.y > 184.0:
			d = Vector3(_rng.randf_range(0, 360), _rng.randf_range(-20, -4), _rng.randf_range(260, 360))
		_drops[i] = d
	queue_redraw()
	_splash -= delta
	if _splash <= 0.0:
		_splash = SPLASH_EVERY
		_make_splash()


func _draw() -> void:
	for d in _drops:
		var p := Vector2(roundf(d.x), roundf(d.y))
		# 빠른 빗줄기는 가깝고 길게, 느린 것은 멀고 흐리게. 픽셀 단위 사각형 둘로 살짝 비스듬히.
		if d.z > 320.0:
			draw_rect(Rect2(p, Vector2(1, 3)), STREAK)
			draw_rect(Rect2(p + Vector2(-1, 3), Vector2(1, 3)), STREAK)
		else:
			draw_rect(Rect2(p, Vector2(1, 2)), STREAK_FAR)
			draw_rect(Rect2(p + Vector2(-1, 2), Vector2(1, 2)), STREAK_FAR)


## 화면 안 아무 데나 땅 윗면을 골라 아주 작은 소리 빛을 낸다.
func _make_splash() -> void:
	var stage := Stage.current
	if stage == null or stage.vision == null:
		return
	var center := stage.camera.get_screen_center_position()
	var x := center.x + _rng.randf_range(-170.0, 170.0)
	var top := center.y - 95.0
	var map := stage.map
	var c := map.cell_of(Vector2(x, top))
	for k in 14:
		var cy := c.y + k
		if cy < 0:
			continue
		if map.is_solid(c.x, cy) or map.is_oneway(c.x, cy):
			stage.vision.emit(Vector2(x, cy * LevelMap.TILE - 2.0), SoundVision.Ch.ENV, 1.1, 0.16)
			return
