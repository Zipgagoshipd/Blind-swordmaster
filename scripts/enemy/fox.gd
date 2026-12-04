class_name Fox
extends Enemy
## 여우불. 세 꼬리 여우. 가까이 붙지 않고 거리를 둔 채 도깨비불을 뱉는다.
## 뱉기 전에 짧게 캥캥 운다. 불은 막으면 꺼지고, 받아치면 여우에게 되돌아간다.
## 바짝 다가가면 뒤로 껑충 물러난다. 몸은 약하다.

@export var keep_away := 56.0      ## 이보다 가까우면 물러난다
@export var preferred := 100.0     ## 이 거리쯤에서 쏜다
@export var hop_speed := 150.0

var _crackle := 2.0
var _hop_cd := 0.0


## 꼬리 끝 불씨가 가끔 타닥거려서 어디 있는지 들킨다.
func ambient_tick(delta: float) -> void:
	_hop_cd = maxf(0.0, _hop_cd - delta)
	if state != State.CALM and state != State.SUSPICIOUS:
		return
	_crackle -= delta
	if _crackle <= 0.0:
		_crackle = randf_range(2.6, 4.4)
		make_sound("fire_crackle", 2.2, 0.5, 0.0, -12.0)


## 멀리서도 쏜다. 위아래로 조금 떨어져 있어도 된다.
func _in_attack_range(p: Player) -> bool:
	var d := p.global_position - global_position
	return absf(d.x) <= attack_range and absf(d.y) < 56.0


## 추격: 알맞은 거리를 지키며 쏜다. 너무 가까우면 뒤로 뛴다.
func _chase(delta: float) -> void:
	var p := _tracked_player()
	if p == null:
		super._chase(delta)
		return
	target = p.global_position
	target_player = p
	if not is_on_floor():
		return   # 뛰는 중에는 그대로 날아간다
	var dx := p.global_position.x - global_position.x
	var dir := 1 if dx > 0.0 else -1
	if absf(dx) < keep_away and _hop_cd <= 0.0:
		_hop_back(dir)
		return
	if _in_attack_range(p) and _cooldown <= 0.0:
		facing = dir
		_start_windup()
		return
	if absf(dx) > preferred:
		_walk_toward(p.global_position.x - dir * preferred, chase_speed, delta, true)
	else:
		_halt(delta)
		facing = dir


## 상대를 본 채로 뒤로 껑충
func _hop_back(dir: int) -> void:
	_hop_cd = 1.2
	facing = dir
	if _drop_ahead(-dir) > max_drop or _wall_ahead(-dir) > 0:
		return
	velocity = Vector2(-dir * hop_speed, -170.0)
	make_sound("enemy_step_light", 2.0, 0.5, 0.0, -8.0)


## 입으로 뱉으니 몸으로 치지는 않는다.
func strike_rect() -> Rect2:
	return Rect2()


## 퉤: 상대 가슴께로 도깨비불을 날린다
func on_strike_start() -> void:
	make_sound("fox_fire", 4.0, 0.9, 0.0, -3.0)
	if Stage.current == null:
		return
	var mouth := global_position + Vector2(facing * 16.0, -14.0)
	var aim := mouth + Vector2(facing * 100.0, 0.0)
	if is_instance_valid(target_player):
		aim = target_player.global_position + Vector2(0.0, -12.0)
	var orb := FoxFire.new()
	Stage.current.effects.add_child(orb)
	orb.launch(mouth, aim, self)
