extends Node
## 손맛 효과: 잠깐 멈춤(히트스톱), 화면 흔들림, 색 갈라짐, 불꽃, 칼자국, 번쩍임, 바람 고리, 흙먼지.
## 불꽃, 칼자국, 번쩍임, 바람 고리는 소리 시야 가림막 위에 그려서 어둠 속에서도 보인다.
## 흙먼지는 가림막 아래에 그려서 소리가 비출 때만 보인다.

var _stop_until := 0
var _stopped := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## 아주 잠깐 시간을 멈춘다 (60~100ms 권장). 겹치면 긴 쪽을 따른다. 길게 멈출수록 화면 색도 크게 갈라진다.
func hitstop(seconds: float) -> void:
	chroma(seconds * 2.5)
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	if not _stopped:
		_stopped = true
		Engine.time_scale = 0.0


func _process(_delta: float) -> void:
	if _stopped and Time.get_ticks_msec() >= _stop_until:
		_stopped = false
		Engine.time_scale = 1.0


## 화면 가장자리 색이 잠깐 갈라진다 (0..1)
func chroma(amount: float) -> void:
	if PostFx.current:
		PostFx.current.kick(amount)


## 화면 흔들림 (설정에서 끌 수 있다)
func shake(amount: float) -> void:
	if not Settings.screen_shake or Stage.current == null:
		return
	Stage.current.camera.add_shake(amount)


## 칼이 부딪힐 때 튀는 픽셀 불꽃
func sparks(pos: Vector2, color: Color, count := 8, dir := Vector2.ZERO, speed := 95.0) -> void:
	if Stage.current == null:
		return
	var s := Sparks.new()
	Stage.current.effects.add_child(s)
	s.burst(pos, color, count, dir, speed)


## 베기 궤적 (초승달)
func arc(center: Vector2, radius: float, facing: int, color: Color, life := 0.13) -> void:
	if Stage.current == null:
		return
	var t := SlashTrail.new()
	Stage.current.effects.add_child(t)
	t.set_arc(center, radius, facing, color, life)


## 발도 궤적 (곧은 선)
func streak(from: Vector2, to: Vector2, color: Color, life := 0.22) -> void:
	if Stage.current == null:
		return
	var t := SlashTrail.new()
	Stage.current.effects.add_child(t)
	t.set_streak(from, to, color, life)


## 맞은 자리의 별빛. ring 이면 받아친 순간처럼 고리가 퍼진다.
func flash(pos: Vector2, color: Color, size := 7.0, ring := false) -> void:
	if Stage.current == null:
		return
	var f := ImpactFlash.new()
	Stage.current.effects.add_child(f)
	f.setup(pos, color, size, ring)


## 공중 점프 때 발밑의 바람 고리
func air_ring(pos: Vector2, color: Color) -> void:
	if Stage.current == null:
		return
	var r := AirRing.new()
	Stage.current.effects.add_child(r)
	r.setup(pos, color)


## 발밑 흙먼지: 착지나 미끄러짐. dir 이 0 이면 양옆으로, 아니면 그쪽으로 날린다.
func dust(pos: Vector2, amount := 6, dir := 0.0) -> void:
	if Stage.current == null:
		return
	var d := DustPuff.new()
	Stage.current.add_child(d)
	d.burst(pos, amount, dir)
