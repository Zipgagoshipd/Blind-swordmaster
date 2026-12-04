class_name RoyalArrow
extends Node2D
## 화살비의 화살 하나. 이 노드의 자리가 꽂힐 곳 (땅 위).
## 꽂히기 0.55초 전 그 자리에서 바람 소리가 나고 땅이 주홍으로 드러난다. 화살은 하늘에서 곧게 떨어지고,
## 떨어지는 길에 닿은 사람은 맞는다 (그쪽을 보고 막으면 막힌다). 꽂힌 화살은 잠깐 남았다가 사라진다.

const COL := SoundVision.COL_ENEMY
const FALL_TIME := 0.55        ## 바람 소리부터 꽂히기까지
const DROP := 150.0            ## 이만큼 위에서 떨어진다
const SHAFT := 12.0            ## 화살 길이
const STUCK_TIME := 1.6

var source: Node2D             ## 쏘게 한 대왕 요괴
var delay := 0.0               ## 바람 소리가 나기까지 기다리는 시간 (화살마다 조금씩 다르게)

var _t := 0.0
var _started := false
var _landed := false
var _tip := 0.0                ## 화살촉 높이 (땅에서 위로, 양수)
var _hit := {}


func _physics_process(delta: float) -> void:
	if not _started:
		delay -= delta
		if delay > 0.0:
			return
		_start()
	_t += delta
	if _landed:
		if _t >= STUCK_TIME:
			queue_free()
		queue_redraw()
		return
	var k := clampf(_t / FALL_TIME, 0.0, 1.0)
	var prev := _tip
	_tip = DROP * (1.0 - k * k)     # 점점 빨라지며 떨어진다
	_hit_on_the_way(prev, _tip)
	if k >= 1.0:
		_land()
	queue_redraw()


## 바람 소리: 꽂힐 자리가 미리 들린다
func _start() -> void:
	_started = true
	_t = 0.0
	_tip = DROP
	Sfx.play_at("arrow_whistle", global_position + Vector2(0.0, -24.0), -6.0, randf_range(0.95, 1.1))
	if SoundVision.current:
		SoundVision.current.emit(global_position + Vector2(0.0, -4.0), SoundVision.Ch.ENEMY, 2.2, 0.6)


## 지난 프레임과 이번 프레임 사이에 화살이 지나간 길에 사람이 있으면 맞는다
func _hit_on_the_way(from_h: float, to_h: float) -> void:
	if Stage.current == null:
		return
	var top := global_position.y - from_h - SHAFT
	var path := Rect2(global_position.x - 2.0, top, 4.0, (from_h - to_h) + SHAFT)
	for p in Stage.current.players:
		if p.downed or _hit.has(p) or not path.intersects(p.hurt_rect()):
			continue
		_hit[p] = true
		p.receive_attack(self, 1, global_position + Vector2(0.0, -to_h))


func _land() -> void:
	_landed = true
	_t = 0.0
	_tip = 0.0
	Sfx.play_at("arrow_thud", global_position, -4.0, randf_range(0.9, 1.1))
	if SoundVision.current:
		SoundVision.current.emit(global_position + Vector2(0.0, -4.0), SoundVision.Ch.ENEMY, 3.0, 0.7)
	Fx.dust(global_position, 3)
	Fx.sparks(global_position + Vector2(0.0, -1.0), COL, 3, Vector2(0.0, -1.0), 50.0)


func _draw() -> void:
	if not _started:
		return
	if _landed:
		# 꽂힌 화살: 비스듬히 박힌 살대와 깃
		var a := clampf(1.0 - _t / STUCK_TIME, 0.0, 1.0)
		draw_rect(Rect2(0, -8, 1, 8), Color(COL, 0.85 * a))
		draw_rect(Rect2(-1, -9, 3, 1), Color(COL, 0.6 * a))
		draw_rect(Rect2(-1, -1, 3, 1), Color(COL, 0.4 * a))
		return
	# 꽂힐 자리: 땅에 가는 주홍 줄이 점점 짙어진다
	var k := clampf(_t / FALL_TIME, 0.0, 1.0)
	var w := 3.0 + 4.0 * k
	draw_rect(Rect2(-roundf(w * 0.5), -1, roundf(w), 1), Color(COL, 0.25 + 0.55 * k))
	# 떨어지는 화살: 화살촉, 살대, 뒤로 끌리는 빛
	var tip_y := -roundf(_tip)
	draw_rect(Rect2(0, tip_y - SHAFT, 1, SHAFT), Color(COL, 0.9))
	draw_rect(Rect2(-1, tip_y - 2, 3, 2), Color(SoundVision.COL_FLASH, 0.9))
	draw_rect(Rect2(-1, tip_y - SHAFT, 3, 1), Color(COL, 0.7))
	draw_rect(Rect2(0, tip_y - SHAFT - 10, 1, 10), Color(COL, 0.25))
