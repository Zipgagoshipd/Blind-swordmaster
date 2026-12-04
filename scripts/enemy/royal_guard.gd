class_name RoyalGuard
extends Enemy
## 호위 요괴. 전립을 쓰고 창을 든 군사로 들린다. 마지막 마당과 대왕 요괴 곁을 지킨다.
## 걸을 때마다 쇠미늘이 짤랑여서 어디 있는지 들킨다. 창이 길어 조금 떨어진 곳에서 찌른다.
## 대왕 요괴가 부르면 마당 끝에서 달려 나와 곧바로 쫓아온다.

var _jingle := 2.5


func ambient_tick(delta: float) -> void:
	if state != State.CALM and state != State.SUSPICIOUS:
		return
	_jingle -= delta
	if _jingle <= 0.0:
		_jingle = randf_range(3.5, 5.5)
		make_sound("armor_step", 2.2, 0.5, 0.0, -14.0)


## 창은 앞으로 길게, 허리 높이로 찌른다.
func strike_rect() -> Rect2:
	var x0 := global_position.x if facing > 0 else global_position.x - attack_reach
	return Rect2(x0, global_position.y - 22.0, attack_reach, 16.0)


## 대왕 요괴의 호령을 듣고 달려 나온다.
func rally(p: Player) -> void:
	_alert(p.global_position, p)
