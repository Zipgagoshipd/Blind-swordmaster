class_name Bandit
extends Enemy
## 산적. 발소리가 크고 둔하다. 정면으로 달려든다. 가끔 거친 숨소리.

var _breath := 2.0


func ambient_tick(delta: float) -> void:
	if state != State.CALM and state != State.SUSPICIOUS:
		return
	_breath -= delta
	if _breath <= 0.0:
		_breath = randf_range(3.0, 4.6)
		make_sound("breath", 2.0, 0.55, 0.0, -11.0)
