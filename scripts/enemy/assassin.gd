class_name Assassin
extends Enemy
## 맨발 자객. 발소리가 거의 없고 숨도 죽인다. 칼 뽑는 소리만 크다.
## 지팡이나 방울 소리로 먼저 찾아내야 한다.

var _listen := 3.0


## 가만히 서서 귀를 기울이다가 가끔 반대쪽으로 돌아선다.
func ambient_tick(delta: float) -> void:
	if state != State.CALM:
		return
	_listen -= delta
	if _listen <= 0.0:
		_listen = randf_range(3.0, 6.0)
		facing = -facing
		_patrol_dir = facing
