class_name Wraith
extends Enemy
## 창귀. 발이 땅에 닿지 않고 떠다녀서 발소리가 없다. 대신 가끔 낮게 앓는 소리를 낸다.
## 길게 울고 나서 상대를 향해 비스듬히 내리꽂으며 할퀸다. 맞으면 허공으로 밀려난다.
## 쫓는 상대의 발보다 조금 떠 있어서 칼이 닿는다. 높이 떠 있을 때는 뛰어서 벤다.

@export var hover := 12.0         ## 쫓는 상대의 발보다 이만큼 떠 있다
@export var fly_accel := 260.0
@export var dive_speed := 210.0

var _moan := 2.0
var _bob := 0.0


func ambient_tick(delta: float) -> void:
	_bob += delta
	if state != State.CALM and state != State.SUSPICIOUS:
		return
	_moan -= delta
	if _moan <= 0.0:
		_moan = randf_range(3.5, 6.0)
		make_sound("wraith_moan", 2.6, 0.55, 0.0, -10.0)


## 날아서 간다. 평소에는 처음 자리 높이에, 쫓을 때는 상대보다 조금 위에 머문다.
func _walk_toward(x: float, speed: float, delta: float, _bold: bool) -> bool:
	_blocked = false
	var goal_y := home.y if state == State.CALM else target.y - hover
	goal_y += sin(_bob * 2.2) * 3.0
	var to := Vector2(x, goal_y) - global_position
	if absf(to.x) > 2.0:
		facing = 1 if to.x > 0.0 else -1
	var want := Vector2(clampf(to.x * 3.0, -speed, speed), clampf(to.y * 3.0, -speed * 0.8, speed * 0.8))
	velocity = velocity.move_toward(want, fly_accel * delta)
	if is_on_wall() and absf(to.x) > 8.0:
		_blocked = true
	return absf(to.x) < 4.0


## 멈출 때도 제자리에서 살짝 오르내린다.
func _halt(delta: float) -> void:
	velocity = velocity.move_toward(Vector2(0.0, sin(_bob * 2.2) * 6.0), 500.0 * delta)


## 할퀴는 범위는 몸 둘레
func strike_rect() -> Rect2:
	return Rect2(global_position.x - 12.0 + facing * 6.0, global_position.y - 24.0, 24.0, 28.0)


## 내리꽂기: 상대의 가슴께를 겨눈다
func on_strike_start() -> void:
	make_sound(swing_sound, 4.0, 0.9, 0.0, -4.0)
	var aim := global_position + Vector2(facing * 30.0, hover)
	if is_instance_valid(target_player):
		aim = target_player.global_position + Vector2(0.0, -8.0)
	velocity = (aim - center()).normalized() * dive_speed


func _strike(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 260.0 * delta)
	if _strike_players(strike_rect()):
		return
	if _state_time >= strike_time:
		_end_attack()


## 맞으면 허공으로 밀려난다
func on_flinch(side: float, kind: String) -> void:
	_set_state(State.HURT)
	velocity = Vector2(-side * (150.0 if kind == "fan" else 110.0), -30.0)
	anim.play("hurt", true)


## 쓰러지면 흩어지며 천천히 가라앉는다 (떨어지는 소리는 없다)
func _dead_process(delta: float) -> void:
	_corpse_time += delta
	velocity = velocity.move_toward(Vector2(0.0, 12.0), 200.0 * delta)
	move_and_slide()
	anim.update(delta)
	if _corpse_time > 2.0:
		queue_free()


## 다시 시작할 때 떠 있던 자리로
func reset_to_home() -> void:
	super.reset_to_home()
	_bob = 0.0
