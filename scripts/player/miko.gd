class_name Miko
extends Player
## 2P 무녀. 눈을 가린 채 부채와 방울을 쓴다.
##   공격: 부채로 짧게 쳐서 밀어낸다 (검보다 짧고 느리다)
##   막기: 부적. 때맞춰 막으면 적이 검객의 패링보다 오래 굳는다
##   소리: 방울. 훨씬 넓게 드러나지만 오래 기다려야 하고 적이 더 많이 몰려온다
##   공격을 길게 눌렀다 떼기: 정화. 근처 흉내 요괴의 가짜 파동과 정체가 옥색으로 드러난다

@export_group("부채")
@export var fan_time := 0.36
@export var fan_active_from := 0.06
@export var fan_active_to := 0.17
@export var fan_reach := 22.0

@export_group("정화")
@export var charge_time := 0.6
@export var purify_radius := 150.0
@export var purify_seconds := 4.5
@export var purify_cooldown := 8.0

@export_group("방울")
@export var bell_cooldown := 3.0
@export var bell_radius := 22.0

var _fan := 0.0
var _fan_hits := {}
var _hold := 0.0
var _charged := false
var _purify_anim := 0.0
var _purify_cd := 0.0
var _bell_cd := 0.0
var _bell_time := 0.0


func animation_table() -> Dictionary:
	var t := super.animation_table()
	t["attack"] = {"row": 4, "frames": 6, "fps": 18.0, "loop": false}
	t["pray"] = {"row": 6, "frames": 1, "fps": 1.0, "loop": false}
	t["purify"] = {"row": 6, "start": 1, "frames": 5, "fps": 11.0, "loop": false}
	t["tap"] = {"row": 9, "frames": 4, "fps": 14.0, "loop": false}
	return t


func handle_actions(delta: float) -> void:
	_bell_cd = maxf(0.0, _bell_cd - delta)
	_purify_cd = maxf(0.0, _purify_cd - delta)
	_bell_time = maxf(0.0, _bell_time - delta)
	_purify_anim = maxf(0.0, _purify_anim - delta)
	if _fan > 0.0:
		_update_fan(delta)
	_attack_input(delta)
	if control_lock <= 0.0 and input.just_pressed("sound") and _bell_cd <= 0.0 and _fan <= 0.0 and not _charged:
		_ring_bell()


## 누르면 부채, 계속 누르면 기도 자세, 떼면 정화
func _attack_input(delta: float) -> void:
	if control_lock > 0.0 or blocking or _purify_anim > 0.0:
		_hold = 0.0
		_charged = false
		return
	if input.just_pressed("attack") and _fan <= 0.0:
		_start_fan()
		_hold = 0.0
	if input.pressed("attack"):
		_hold += delta
		if not _charged and _hold >= charge_time and _fan <= 0.0 and _purify_cd <= 0.0:
			_charged = true
			Fx.sparks(global_position + Vector2(0.0, -24.0), SoundVision.COL_PURIFY, 4, Vector2(0.0, -1.0), 35.0)
	else:
		if _charged:
			_purify()
		_charged = false
		_hold = 0.0


func _start_fan() -> void:
	_fan = fan_time
	_fan_hits.clear()
	anim.play("attack", true)
	make_noise(2.5, 0.5, 0.25, "fan", -5.0, false, global_position + Vector2(facing * 10.0, -12.0))
	Fx.arc(global_position + Vector2(facing * 5.0, -12.0), 11.0, facing, color())


func _update_fan(delta: float) -> void:
	var t := fan_time - _fan
	_fan = maxf(0.0, _fan - delta)
	if t >= fan_active_from and t <= fan_active_to:
		hit_enemies(front_rect(fan_reach, 24.0), 1, "fan", _fan_hits)


## 정화: 가짜 파동은 옥색으로 물들고, 근처에 숨은 흉내 요괴의 정체가 드러난다.
func _purify() -> void:
	_purify_cd = purify_cooldown
	_purify_anim = 0.5
	anim.play("purify", true)
	var at := global_position + Vector2(0.0, -14.0)
	if SoundVision.current:
		SoundVision.current.purify(at, purify_radius, purify_seconds)
	make_noise(6.0, 0.7, 0.2, "purify", -3.0)
	for n in get_tree().get_nodes_in_group("enemies"):
		if n is Mimic and (n as Mimic).global_position.distance_to(at) <= purify_radius:
			(n as Mimic).reveal(1.0, 2.2, SoundVision.COL_PURIFY)
	Fx.sparks(at, SoundVision.COL_PURIFY, 14, Vector2.ZERO, 70.0)


## 방울: 지팡이보다 훨씬 넓게 퍼진다. 숨은 가시도 드러나고 적이 몰려온다.
func _ring_bell() -> void:
	_bell_cd = bell_cooldown
	_bell_time = 0.3
	anim.play("tap", true)
	make_noise(bell_radius, 1.0, 1.0, "bell_2p", -1.0, true, global_position + Vector2(-facing * 4.0, -18.0))


func on_parry(attacker: Node2D) -> void:
	var at := (global_position + attacker.global_position) * 0.5 + Vector2(0.0, -14.0)
	# 부적이 타오르며 적을 붙잡는다
	make_noise(10.0, 1.0, 0.5, "talisman", 0.0, true, at)
	anim.play("block", true)
	Fx.hitstop(0.1)
	Fx.shake(2.5)
	Fx.sparks(at, color(), 12, Vector2(facing, -0.6), 110.0)
	Fx.sparks(at, SoundVision.COL_FLASH, 6, Vector2.ZERO, 60.0)
	Fx.flash(at, color(), 8.0, true)


func on_block(attacker: Node2D) -> void:
	var at := (global_position + attacker.global_position) * 0.5 + Vector2(0.0, -14.0)
	make_noise(5.0, 0.8, 0.35, "clang_block", -4.0, false, at)
	velocity.x = -facing * 120.0
	Fx.hitstop(0.05)
	Fx.shake(1.5)
	Fx.sparks(at, color(), 5, Vector2(facing, -0.3), 80.0)
	Fx.flash(at, color(), 5.0)


func cancel_actions() -> void:
	_fan = 0.0
	_charged = false
	_hold = 0.0
	_purify_anim = 0.0


func action_animation() -> String:
	if _purify_anim > 0.0:
		return "purify"
	if _fan > 0.0:
		return "attack"
	if _charged:
		return "pray"
	if _bell_time > 0.0:
		return "tap"
	if blocking:
		return "block"
	return ""


func move_speed_scale() -> float:
	if _charged or _purify_anim > 0.0:
		return 0.3
	if _fan > 0.0:
		return 0.55
	return super.move_speed_scale()


func can_turn() -> bool:
	return super.can_turn() and _fan <= 0.0


func can_block() -> bool:
	return super.can_block() and _fan <= 0.0 and not _charged and _purify_anim <= 0.0


func sound_cooldown_ratio() -> float:
	return _bell_cd / bell_cooldown


func special_cooldown_ratio() -> float:
	return _purify_cd / purify_cooldown
