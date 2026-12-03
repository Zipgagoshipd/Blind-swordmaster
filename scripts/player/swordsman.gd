class_name Swordsman
extends Player
## 1P 검객. 지팡이 속에 칼을 숨긴 죽장검을 쓴다.
## 소리: 지팡이로 땅을 두드려 크게 퍼지는 음파를 낸다 (근처 적도 듣고 다가온다).

@export_group("지팡이")
@export var staff_cooldown := 1.4
@export var staff_radius := 15.0

var _staff_cd := 0.0
var _tap_time := 0.0


func animation_table() -> Dictionary:
	var t := super.animation_table()
	t["tap"] = {"row": 9, "frames": 3, "fps": 14.0, "loop": false}
	return t


func handle_actions(delta: float) -> void:
	_staff_cd = maxf(0.0, _staff_cd - delta)
	_tap_time = maxf(0.0, _tap_time - delta)
	if control_lock <= 0.0 and input.just_pressed("sound") and _staff_cd <= 0.0:
		_tap_staff()


func action_animation() -> String:
	if _tap_time > 0.0:
		return "tap"
	return ""


## 지팡이 두드리기: 가장 중요한 탐지 수단. 숨은 가시도 드러난다.
func _tap_staff() -> void:
	_staff_cd = staff_cooldown
	_tap_time = 0.22
	anim.play("tap", true)
	make_noise(staff_radius, 1.0, 1.0, "staff_tap", -1.0, true, global_position + Vector2(facing * 8.0, -6.0))


## HUD 용: 지팡이를 다시 쓸 수 있기까지 남은 비율 (0이면 준비됨)
func sound_cooldown_ratio() -> float:
	return _staff_cd / staff_cooldown
