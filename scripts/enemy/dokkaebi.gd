class_name Dokkaebi
extends Enemy
## 도깨비. 덩치가 크고 단단하다: 방망이를 치켜들고 내려치는 동안은 맞아도 멈추지 않는다.
## 으르렁거리며 방망이를 치켜든 뒤 내려친다. 내려친 자리에서 땅울림이 양옆으로 퍼진다 (뛰어넘거나 막는다).
## 혼자 있을 때 낄낄거려서 어디 있는지 들킨다.

@export var quake_radius := 72.0   ## 땅울림이 퍼지는 거리
@export var quake_speed := 150.0

var _mutter := 3.0


func ambient_tick(delta: float) -> void:
	if state != State.CALM and state != State.SUSPICIOUS:
		return
	_mutter -= delta
	if _mutter <= 0.0:
		_mutter = randf_range(4.5, 7.5)
		make_sound("dokkaebi_laugh", 3.0, 0.6, 0.0, -13.0)


## 방망이는 머리 위에서 발밑까지 앞쪽을 넓게 쓴다.
func strike_rect() -> Rect2:
	var x0 := global_position.x - 6.0 if facing > 0 else global_position.x - attack_reach + 6.0
	return Rect2(x0, global_position.y - 40.0, attack_reach, 40.0)


## 쿵: 내려친 자리에서 흙먼지와 땅울림
func on_strike_start() -> void:
	var at := global_position + Vector2(facing * 24.0, 0.0)
	make_sound("club_smash", 9.0, 1.0, 0.0, -1.0)
	Fx.shake(4.0)
	Fx.dust(at, 12)
	if Stage.current == null:
		return
	var ring := ShockRing.new()
	ring.source = self
	ring.position = at
	ring.speed = quake_speed
	ring.max_radius = quake_radius
	Stage.current.effects.add_child(ring)
