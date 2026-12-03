class_name Swordsman
extends Player
## 1P 검객. 지팡이 속에 칼을 숨긴 죽장검을 쓴다.
##   공격: 베기 / 막기: 패링 / 소리: 지팡이 두드리기
##   공격을 길게 눌렀다 떼기: 발도 (앞으로 뛰어들며 베기, 그동안 맞지 않는다)

@export_group("베기")
@export var slash_time := 0.3
@export var slash_active_from := 0.04  ## 베기 시작 후 이때부터
@export var slash_active_to := 0.15    ## 이때까지 맞는다
@export var slash_reach := 30.0

@export_group("발도")
@export var charge_time := 0.5         ## 공격 키를 이만큼 누르고 있으면 자세를 잡는다
@export var iaido_speed := 540.0
@export var iaido_time := 0.14
@export var iaido_cooldown := 2.5
@export var iaido_damage := 2

@export_group("지팡이")
@export var staff_cooldown := 1.4
@export var staff_radius := 15.0

var _slash := 0.0           ## 베기 남은 시간
var _slash_hits := {}
var _hold := 0.0            ## 공격 키를 누르고 있는 시간
var _charged := false       ## 발도 자세
var _dash := 0.0            ## 발도 남은 시간
var _dash_from := Vector2.ZERO
var _dash_hits := {}
var _dash_ghost := 0.0
var _iaido_cd := 0.0
var _staff_cd := 0.0
var _tap_time := 0.0


func animation_table() -> Dictionary:
	var t := super.animation_table()
	t["attack"] = {"row": 4, "frames": 6, "fps": 20.0, "loop": false}
	t["stance"] = {"row": 6, "frames": 1, "fps": 1.0, "loop": false}
	t["iaido"] = {"row": 6, "start": 1, "frames": 5, "fps": 26.0, "loop": false}
	t["tap"] = {"row": 9, "frames": 4, "fps": 16.0, "loop": false}
	return t


func handle_actions(delta: float) -> void:
	_staff_cd = maxf(0.0, _staff_cd - delta)
	_iaido_cd = maxf(0.0, _iaido_cd - delta)
	_tap_time = maxf(0.0, _tap_time - delta)
	if _dash > 0.0:
		_update_dash(delta)
		return
	if _slash > 0.0:
		_update_slash(delta)
	_attack_input(delta)
	if control_lock <= 0.0 and input.just_pressed("sound") and _staff_cd <= 0.0 and _slash <= 0.0 and not _charged:
		_tap_staff()


## 누르면 바로 베고, 계속 누르고 있으면 발도 자세, 떼면 발도.
func _attack_input(delta: float) -> void:
	if control_lock > 0.0 or blocking:
		_hold = 0.0
		_charged = false
		return
	if input.just_pressed("attack") and _slash <= 0.0:
		_start_slash()
		_hold = 0.0
	if input.pressed("attack"):
		_hold += delta
		if not _charged and _hold >= charge_time and _slash <= 0.0 and _iaido_cd <= 0.0:
			_charged = true
			# 칼집 속 칼이 살짝 울린다 (아주 작은 소리)
			make_noise(1.0, 0.5, 0.0, "sheath", -16.0)
			Fx.sparks(global_position + Vector2(facing * 5.0, -14.0), color(), 3, Vector2(0.0, -1.0), 40.0)
	else:
		if _charged:
			_start_iaido()
		_charged = false
		_hold = 0.0


func _start_slash() -> void:
	_slash = slash_time
	_slash_hits.clear()
	anim.play("attack", true)
	velocity.x += facing * 40.0
	make_noise(3.0, 0.5, 0.3, "slash", -4.0, false, global_position + Vector2(facing * 14.0, -12.0))
	Fx.arc(global_position + Vector2(facing * 6.0, -13.0), 15.0, facing, color())


func _update_slash(delta: float) -> void:
	var t := slash_time - _slash
	_slash = maxf(0.0, _slash - delta)
	if t >= slash_active_from and t <= slash_active_to:
		hit_enemies(front_rect(slash_reach, 26.0), 1, "slash", _slash_hits)


func _start_iaido() -> void:
	_iaido_cd = iaido_cooldown
	_dash = iaido_time
	_dash_from = global_position
	_dash_hits.clear()
	_dash_ghost = 0.0
	invincible = maxf(invincible, iaido_time + 0.08)
	velocity = Vector2(facing * iaido_speed, 0.0)
	anim.play("iaido", true)
	make_noise(9.0, 1.0, 0.7, "iaido", -1.0)
	if is_on_floor():
		Fx.dust(global_position, 7, -float(facing))


func _update_dash(delta: float) -> void:
	_dash -= delta
	velocity = Vector2(facing * iaido_speed, 0.0)
	# 지나온 길 전체가 칼에 닿는다
	var x0 := minf(_dash_from.x, global_position.x) - 6.0
	var x1 := maxf(_dash_from.x, global_position.x) + 14.0
	var path := Rect2(x0, global_position.y - 26.0, x1 - x0, 26.0)
	hit_enemies(path, iaido_damage, "iaido", _dash_hits)
	# 지나간 자리에 잔상
	_dash_ghost -= delta
	if _dash_ghost <= 0.0 and SoundVision.current:
		_dash_ghost = 0.035
		var c := color()
		c.a = 0.7
		SoundVision.current.ghosts.snapshot(sprite, c, 0.3)
	if _dash <= 0.0:
		_dash = 0.0
		velocity.x = facing * 60.0
		Fx.streak(_dash_from + Vector2(0.0, -13.0), global_position + Vector2(facing * 10.0, -13.0), color())


## 지팡이 두드리기: 가장 중요한 탐지 수단. 숨은 가시도 드러난다. 근처 적도 듣고 온다.
func _tap_staff() -> void:
	_staff_cd = staff_cooldown
	_tap_time = 0.22
	anim.play("tap", true)
	make_noise(staff_radius, 1.0, 0.8, "staff_tap", -1.0, true, global_position + Vector2(facing * 8.0, -6.0))


func on_parry(attacker: Node2D) -> void:
	var at := (global_position + attacker.global_position) * 0.5 + Vector2(0.0, -14.0)
	# 쨍: 칼끼리 부딪는 소리가 넓게 퍼져 주변이 드러난다
	make_noise(12.0, 1.0, 0.6, "clang_parry", 0.0, true, at)
	anim.play("block", true)
	Fx.hitstop(0.1)
	Fx.shake(3.0)
	Fx.sparks(at, SoundVision.COL_FLASH, 16, Vector2(facing, -0.5), 130.0)
	Fx.flash(at, SoundVision.COL_FLASH, 9.0, true)


func on_block(attacker: Node2D) -> void:
	var at := (global_position + attacker.global_position) * 0.5 + Vector2(0.0, -14.0)
	make_noise(6.0, 0.8, 0.4, "clang_block", -3.0, false, at)
	velocity.x = -facing * 110.0
	Fx.hitstop(0.05)
	Fx.shake(1.5)
	Fx.sparks(at, color(), 6, Vector2(facing, -0.3), 90.0)
	Fx.flash(at, color(), 5.0)


func cancel_actions() -> void:
	_slash = 0.0
	_dash = 0.0
	_charged = false
	_hold = 0.0


func action_animation() -> String:
	if _dash > 0.0:
		return "iaido"
	if _slash > 0.0:
		return "attack"
	if _charged:
		return "stance"
	if _tap_time > 0.0:
		return "tap"
	if blocking:
		return "block"
	return ""


func move_speed_scale() -> float:
	if _charged:
		return 0.35
	if _slash > 0.0:
		return 0.5
	return super.move_speed_scale()


func can_turn() -> bool:
	return super.can_turn() and _slash <= 0.0 and _dash <= 0.0


func can_jump() -> bool:
	return super.can_jump() and _dash <= 0.0


func can_block() -> bool:
	return super.can_block() and _slash <= 0.0 and _dash <= 0.0 and not _charged


func is_dashing() -> bool:
	return _dash > 0.0


func sound_cooldown_ratio() -> float:
	return _staff_cd / staff_cooldown


func special_cooldown_ratio() -> float:
	return _iaido_cd / iaido_cooldown
