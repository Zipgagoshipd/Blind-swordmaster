class_name InputSlot
extends RefCounted
## 플레이어 한 명이 읽는 입력 상태. Controls 가 매 물리 프레임 채운다.

var index := 0
var active := false
var kb_layout := ""     # "kb1", "kb2" 또는 "" (키보드 안 씀)
var pad := -1           # 이 플레이어 전용 패드. 1P 는 Controls.p1_pad 를 쓴다.
var move := 0.0         # -1..1
var quiet_tilt := false # 스틱을 살짝만 기울였을 때 (조용히 걷기)

var _now := {}
var _before := {}


func pressed(action: String) -> bool:
	return _now.get(action, false)


func just_pressed(action: String) -> bool:
	return _now.get(action, false) and not _before.get(action, false)


func just_released(action: String) -> bool:
	return _before.get(action, false) and not _now.get(action, false)


func is_quiet() -> bool:
	return pressed("quiet") or quiet_tilt


func set_state(state: Dictionary, move_value: float, tilt: bool) -> void:
	_before = _now
	_now = state
	move = move_value
	quiet_tilt = tilt


func clear() -> void:
	_before = {}
	_now = {}
	move = 0.0
	quiet_tilt = false
