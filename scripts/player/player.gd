@abstract
class_name Player
extends CharacterBody2D
## 주인공 공통: 이동, 2단 점프, 조용히 걷기, 달리기, 발소리, 막기와 패링, 체력, 쓰러짐.
## 검객(Swordsman)과 무녀(Miko)가 물려받아 공격/소리/특수기를 채운다.

## 발소리 크기를 정하는 걸음 단계
enum Gait { QUIET, WALK, RUN }

## 적의 공격을 받은 결과
enum Defense { HIT, BLOCKED, PARRIED, MISSED }

## 걸음마다 나는 소리. radius 는 음파가 퍼지는 칸 수, hear 는 적이 듣는 크기.
const STEP := {
	Gait.QUIET: {"radius": 1.2, "power": 0.3, "hear": 0.0, "sound": "step_quiet", "db": -18.0, "stride": 18.0},
	Gait.WALK: {"radius": 3.0, "power": 0.6, "hear": 0.35, "sound": "step", "db": -9.0, "stride": 21.0},
	Gait.RUN: {"radius": 5.0, "power": 0.8, "hear": 0.7, "sound": "step_run", "db": -3.0, "stride": 27.0},
}

@export var player_index := 0

@export_group("걷기")
@export var walk_speed := 88.0
@export var run_speed := 132.0
@export var quiet_speed := 40.0
@export var run_after := 0.6         ## 같은 방향으로 이만큼 걸으면 달리기
@export var ground_accel := 1100.0
@export var ground_friction := 1500.0
@export var air_accel := 850.0
@export var air_friction := 320.0

@export_group("점프")
@export var gravity := 980.0
@export var fall_gravity_mult := 1.35
@export var max_fall_speed := 420.0
@export var jump_speed := 330.0      ## 한 번 누르면 늘 같은 높이 (세 칸 반)
@export var air_jump_speed := 300.0  ## 공중에서 한 번 더 누르면 (세 칸 남짓 더)
@export var air_jumps := 1           ## 공중에서 더 뛸 수 있는 횟수
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12
@export var attack_buffer_time := 0.15  ## 휘두르는 중에 누른 공격은 이만큼 기억했다가 끝나자마자 낸다

@export_group("전투")
@export var max_hp := 5
@export var parry_window := 0.2      ## 막기를 누른 직후 이 시간 안에 맞으면 패링
@export var parry_lock := 0.45       ## 막기 연타로 패링을 남발하지 못하게
@export var parry_stun := 1.1        ## 패링당한 적이 비틀거리는 시간 (그동안 두 배로 아프다)
@export var block_speed_scale := 0.45
@export var hurt_invincible := 1.0

@export_group("보이기")
@export var faint_alpha := 0.38      ## 아무 소리도 없을 때의 희미한 정도

var input: InputSlot
var facing := 1
var gait := Gait.WALK
var on_oneway := false
var last_safe_position := Vector2.ZERO
var control_lock := 0.0              ## 잠깐 조작을 막는 시간 (피격 등)

var hp := 5
var blocking := false
var downed := false
var invincible := 0.0
var revive_progress := 0.0           ## 동료가 일으켜 세우는 중 (0..1)

var _coyote := 0.0
var _jump_buffer := 0.0
var _attack_buffer := 0.0
var _move_hold := 0.0
var _air_jumps_left := 0
var _was_on_floor := false
var _fall_speed_peak := 0.0
var _drop_timer := 0.0
var _safe_timer := 0.0
var _step_dist := 0.0
var _prev_x := 0.0
var _parry_left := 0.0
var _parry_cool := 0.0
var _hurt_time := 0.0
var _spike_return := 0.0
var _flash := 0.0
var _down_pulse := 0.0

@onready var sprite: Sprite2D = $Sprite
var anim: SheetAnimator


func _ready() -> void:
	hp = max_hp
	anim = SheetAnimator.new(sprite, animation_table())
	anim.play("idle")
	last_safe_position = global_position
	_prev_x = global_position.x
	add_to_group("players")


# ---------------------------------------------------------------- 자식이 채우는 것

## 공격, 소리, 특수기 입력 처리 (매 물리 프레임, 이동보다 먼저)
@abstract func handle_actions(delta: float) -> void

## 동작 중이면 그 애니메이션 이름, 아니면 ""
@abstract func action_animation() -> String

## 패링에 성공했을 때 (소리, 불꽃 등)
@abstract func on_parry(attacker: Node2D) -> void

## 그냥 막았을 때
@abstract func on_block(attacker: Node2D) -> void

## 맞거나 쓰러져서 하던 동작을 끊을 때
@abstract func cancel_actions() -> void

## HUD 용: 소리 기술을 다시 쓰기까지 남은 비율 (0이면 준비됨)
@abstract func sound_cooldown_ratio() -> float

## HUD 용: 특수기를 다시 쓰기까지 남은 비율
@abstract func special_cooldown_ratio() -> float


## 행 번호는 tools/gen_characters.py 와 같아야 한다. 자식이 동작 애니메이션을 더한다.
func animation_table() -> Dictionary:
	return {
		"idle": {"row": 0, "frames": 6, "fps": 6.0, "loop": true},
		"walk": {"row": 1, "frames": 8, "fps": 12.0, "loop": true},
		"run": {"row": 2, "frames": 8, "fps": 15.0, "loop": true},
		"jump": {"row": 3, "frames": 3, "fps": 1.0, "loop": false},
		"block": {"row": 5, "frames": 2, "fps": 8.0, "loop": false},
		"hurt": {"row": 7, "frames": 2, "fps": 8.0, "loop": false},
		"down": {"row": 8, "frames": 3, "fps": 7.0, "loop": false},
		"sneak": {"row": 10, "frames": 8, "fps": 9.0, "loop": true},
	}


## 소리 채널 (1P 청백, 2P 연보라)
func channel() -> int:
	return SoundVision.Ch.P1 if player_index == 0 else SoundVision.Ch.P2


func color() -> Color:
	return SoundVision.channel_color(channel())


## 자식이 공격 중 감속 같은 걸 줄 때 덮어쓴다.
func move_speed_scale() -> float:
	return block_speed_scale if blocking else 1.0


## 자식이 공격 중 뒤돌기 금지 등에 쓴다.
func can_turn() -> bool:
	return control_lock <= 0.0


## 자식이 공격 중 점프 금지 등에 쓴다.
func can_jump() -> bool:
	return control_lock <= 0.0


## 자식이 공격 중 막기 금지 등에 쓴다.
func can_block() -> bool:
	return control_lock <= 0.0


## 돌진처럼 중력과 걷기를 잠시 끄는 동작 중인가
func is_dashing() -> bool:
	return false


func is_sneaking() -> bool:
	return gait == Gait.QUIET


# ---------------------------------------------------------------- 매 프레임

func _physics_process(delta: float) -> void:
	if input == null:
		return
	_tick_timers(delta)
	if downed:
		_downed_physics(delta)
		return
	_update_defense()
	handle_actions(delta)
	var dir := _move_input()
	if is_dashing():
		_corner_correction(delta)
	else:
		_horizontal(dir, delta)
		_vertical(delta)
		_corner_correction(delta)
	var vy_before := velocity.y
	move_and_slide()
	_after_move(vy_before)
	_pick_animation(dir)
	anim.update(delta)


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_update_visibility()


func _move_input() -> float:
	if control_lock > 0.0:
		return 0.0
	var m := input.move
	if absf(m) < 0.01:
		return 0.0
	return signf(m)


func _tick_timers(delta: float) -> void:
	control_lock = maxf(0.0, control_lock - delta)
	invincible = maxf(0.0, invincible - delta)
	_hurt_time = maxf(0.0, _hurt_time - delta)
	_parry_left = maxf(0.0, _parry_left - delta)
	_parry_cool = maxf(0.0, _parry_cool - delta)
	_drop_timer = maxf(0.0, _drop_timer - delta)
	if _drop_timer <= 0.0 and not get_collision_mask_value(2):
		set_collision_mask_value(2, true)
	if is_on_floor():
		_coyote = coyote_time
	else:
		_coyote = maxf(0.0, _coyote - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_attack_buffer = maxf(0.0, _attack_buffer - delta)
	if control_lock <= 0.0 and not downed and input.just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	# 가시에 찔리고 잠시 뒤 안전한 땅으로
	if _spike_return > 0.0:
		_spike_return -= delta
		if _spike_return <= 0.0 and not downed:
			return_to_safe_ground()


## 막기 키를 막 누른 순간이 패링 타이밍. 누르고 있으면 그냥 막기.
func _update_defense() -> void:
	var want := input.pressed("block") and can_block()
	if want and not blocking and _parry_cool <= 0.0:
		_parry_left = parry_window
		_parry_cool = parry_lock
	blocking = want


func _horizontal(dir: float, delta: float) -> void:
	if dir != 0.0:
		if signf(dir) == facing:
			_move_hold += delta
		else:
			_move_hold = 0.0
		if can_turn():
			facing = int(signf(dir))
	else:
		_move_hold = 0.0
	if input.is_quiet():
		gait = Gait.QUIET
	elif _move_hold >= run_after and not blocking:
		gait = Gait.RUN
	else:
		gait = Gait.WALK
	var speed := walk_speed
	match gait:
		Gait.QUIET:
			speed = quiet_speed
		Gait.RUN:
			speed = run_speed
	var target := dir * speed * move_speed_scale()
	var on_floor := is_on_floor()
	var accel := ground_accel if on_floor else air_accel
	var friction := ground_friction if on_floor else air_friction
	if dir != 0.0:
		velocity.x = move_toward(velocity.x, target, accel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)


func _vertical(delta: float) -> void:
	var g := gravity
	if velocity.y > 0.0:
		g *= fall_gravity_mult
	velocity.y = minf(velocity.y + g * delta, max_fall_speed)
	if is_on_floor():
		_air_jumps_left = air_jumps
	if _jump_buffer <= 0.0 or not can_jump():
		return
	# 땅(또는 코요테 시간) 위에서 누르면 보통 점프, 공중에서 누르면 한 번 더
	if _coyote > 0.0:
		if input.pressed("down") and on_oneway and is_on_floor():
			_drop_through()
		else:
			velocity.y = -jump_speed
			make_noise(1.5, 0.4, 0.15, "jump", -10.0)
		_jump_buffer = 0.0
		_coyote = 0.0
	elif _air_jumps_left > 0:
		_air_jump()


## 공중 점프: 발밑을 차는 바람 고리와 작은 소리
func _air_jump() -> void:
	_air_jumps_left -= 1
	_jump_buffer = 0.0
	velocity.y = -air_jump_speed
	make_noise(2.0, 0.5, 0.2, "jump", -7.0)
	Fx.air_ring(global_position, color())


## 아래 + 점프: 발판 아래로 내려간다.
func _drop_through() -> void:
	set_collision_mask_value(2, false)
	_drop_timer = 0.25
	position.y += 2.0


## 천장 모서리에 머리를 살짝 걸치면 옆으로 밀어 준다.
func _corner_correction(delta: float) -> void:
	if velocity.y >= 0.0 or is_on_floor():
		return
	var motion := Vector2(0.0, velocity.y * delta)
	if not test_move(global_transform, motion):
		return
	for nudge in [1, 2, 3, 4]:
		for side in [facing, -facing]:
			var offset := Vector2(nudge * side, 0.0)
			if not test_move(global_transform.translated(offset), motion):
				position += offset
				return


func _after_move(vy_before: float) -> void:
	on_oneway = false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < -0.7:
			var col := c.get_collider()
			if col is Node and (col as Node).is_in_group("oneway"):
				on_oneway = true
	var on_floor := is_on_floor()
	if not on_floor:
		_fall_speed_peak = maxf(_fall_speed_peak, vy_before)
	elif not _was_on_floor:
		_land(_fall_speed_peak)
		_fall_speed_peak = 0.0
	_was_on_floor = on_floor
	_footsteps(on_floor)
	_check_spikes()
	# 안전한 땅 위치를 기억해 두었다가 떨어지거나 가시에 찔리면 돌아온다
	if on_floor:
		_safe_timer += get_physics_process_delta_time()
		if _safe_timer > 0.25 and is_safe_ground():
			last_safe_position = global_position
			_safe_timer = 0.0


## 걸은 거리만큼 발소리. 달리면 크고, 조용히 걸으면 거의 없다.
func _footsteps(on_floor: bool) -> void:
	var info: Dictionary = STEP[gait]
	var stride: float = info["stride"]
	if on_floor and absf(velocity.x) > 8.0 and not is_dashing():
		_step_dist += absf(global_position.x - _prev_x)
		if _step_dist >= stride:
			_step_dist = 0.0
			make_noise(info["radius"], info["power"], info["hear"], info["sound"], info["db"])
	else:
		# 멈췄다 다시 걸으면 첫 발소리가 금방 나게
		_step_dist = maxf(_step_dist, stride * 0.6)
	_prev_x = global_position.x


func _land(fall_speed: float) -> void:
	if fall_speed < 120.0:
		return
	var k := clampf((fall_speed - 120.0) / 300.0, 0.0, 1.0)
	make_noise(2.5 + 3.0 * k, 0.6 + 0.3 * k, 0.3 + 0.5 * k, "land", -10.0 + 8.0 * k)
	Fx.dust(global_position, 3 + int(6.0 * k))


func is_safe_ground() -> bool:
	return Stage.current == null or Stage.current.is_safe_spot(global_position)


func _check_spikes() -> void:
	if Stage.current == null or _spike_return > 0.0:
		return
	if Stage.current.spike_at(global_position):
		_spike_return = 0.35
		if invincible <= 0.0:
			take_damage(1, global_position + Vector2(0.0, 12.0))


# ---------------------------------------------------------------- 소리

## 소리를 낸다: 음파(보이는 것, 적이 듣는 것)와 실제 소리를 함께.
func make_noise(radius: float, power: float, hear: float, sound := "", db := 0.0,
		reveals_hidden := false, at := Vector2.INF) -> void:
	var pos := global_position + Vector2(0.0, -6.0) if at == Vector2.INF else at
	if SoundVision.current:
		SoundVision.current.emit(pos, channel(), radius, power, hear, self, reveals_hidden)
	if sound != "":
		Sfx.play_at(sound, pos, db, randf_range(0.95, 1.05))


# ---------------------------------------------------------------- 공격 주고받기

## 앞쪽 사각형 (공격 판정)
func front_rect(reach: float, height: float, behind := 4.0) -> Rect2:
	var x0 := global_position.x - behind if facing > 0 else global_position.x - reach
	return Rect2(x0, global_position.y - height, reach + behind, height)


## 사각형에 걸린 적을 친다. 이미 친 적은 already 에 적어 두어 한 번만 맞힌다.
func hit_enemies(rect: Rect2, damage: int, kind: String, already: Dictionary) -> int:
	var count := 0
	# 적 무리에는 보통 적(Enemy)과 보스가 섞여 있다. 둘 다 is_hittable/hurt_rect/receive_hit 를 갖는다.
	for n in get_tree().get_nodes_in_group("enemies"):
		if already.has(n) or not n.has_method("receive_hit") or not n.call("is_hittable"):
			continue
		var r: Rect2 = n.call("hurt_rect")
		if rect.intersects(r):
			already[n] = true
			if n.call("receive_hit", self, damage, kind):
				count += 1
	return count


## 적의 공격이 닿았다. 정면을 보고 있으면 막거나 패링한다.
func receive_attack(attacker: Node2D, damage: int, from_pos: Vector2) -> Defense:
	if downed or invincible > 0.0:
		return Defense.MISSED
	var side := signf(from_pos.x - global_position.x)
	var facing_it := side == 0.0 or int(side) == facing
	if facing_it and _parry_left > 0.0:
		_parry_left = 0.0
		_parry_cool = 0.0
		_flash = 0.25
		on_parry(attacker)
		Game.on_parry()
		return Defense.PARRIED
	if facing_it and blocking:
		on_block(attacker)
		return Defense.BLOCKED
	take_damage(damage, from_pos)
	return Defense.HIT


func take_damage(amount: int, from_pos: Vector2) -> void:
	if downed or invincible > 0.0:
		return
	hp = maxi(0, hp - amount)
	invincible = hurt_invincible
	_hurt_time = 0.32
	control_lock = 0.32
	blocking = false
	cancel_actions()
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = -float(facing)
	velocity = Vector2(away * 150.0, -150.0)
	make_noise(5.0, 0.9, 0.5, "hurt", -3.0)
	Fx.hitstop(0.08)
	Fx.shake(4.0)
	Fx.sparks(global_position + Vector2(0.0, -14.0), color(), 10)
	Fx.flash(global_position + Vector2(0.0, -14.0), color(), 7.0)
	if hp <= 0:
		_go_down()


func _go_down() -> void:
	downed = true
	blocking = false
	revive_progress = 0.0
	_down_pulse = 0.8
	velocity.x *= 0.3
	anim.play("down", true)
	make_noise(6.0, 0.9, 0.4, "land", 0.0)
	if Stage.current:
		Stage.current.on_player_downed(self)


func _downed_physics(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()
	anim.play("down")
	anim.update(delta)
	# 협동 중이면 가쁜 숨소리로 쓰러진 자리를 알린다 (적에게는 들리지 않을 만큼 작게)
	_down_pulse -= delta
	if _down_pulse <= 0.0:
		_down_pulse = 2.2
		if Stage.current and Stage.current.players.size() > 1:
			make_noise(4.0, 0.55, 0.0, "breath", -14.0)


## 동료가 일으켜 세웠다.
func revive(amount: int) -> void:
	downed = false
	hp = clampi(amount, 1, max_hp)
	revive_progress = 0.0
	invincible = 1.5
	control_lock = 0.2
	anim.play("idle", true)
	make_noise(6.0, 0.8, 0.3, "revive", -2.0)


## 장승에서 다시 시작
func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	hp = max_hp
	downed = false
	blocking = false
	revive_progress = 0.0
	invincible = 1.2
	control_lock = 0.3
	_spike_return = 0.0
	last_safe_position = pos
	_prev_x = pos.x
	cancel_actions()
	anim.play("idle", true)


func heal_full() -> void:
	hp = max_hp


## 맵 밖으로 떨어졌을 때 마지막 안전한 땅으로 돌려놓는다.
func return_to_safe_ground() -> void:
	teleport_to(last_safe_position)


## 순간 이동 (발소리·착지 소리가 엉뚱하게 나지 않게 기록도 맞춘다)
## 공격을 낼 때인가. 휘두르는 중(busy)에 누른 것은 잠깐 기억했다가 끝나자마자 낸다.
func attack_ready(busy: bool) -> bool:
	if input.just_pressed("attack"):
		_attack_buffer = attack_buffer_time
	if busy or _attack_buffer <= 0.0:
		return false
	_attack_buffer = 0.0
	return true


func teleport_to(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_fall_speed_peak = 0.0
	_prev_x = pos.x


## 맞는 범위 (적의 공격 판정용)
func hurt_rect() -> Rect2:
	return Rect2(global_position.x - 5.0, global_position.y - 22.0, 10.0, 22.0)


# ---------------------------------------------------------------- 그리기

func _pick_animation(dir: float) -> void:
	sprite.flip_h = facing < 0
	if _hurt_time > 0.0:
		anim.play("hurt")
		return
	var action := action_animation()
	if action != "":
		anim.play(action)
		return
	if not is_on_floor():
		var f := 0 if velocity.y < -60.0 else (1 if velocity.y < 80.0 else 2)
		anim.play("jump")
		anim.set_frame_index(f)
	elif dir != 0.0:
		match gait:
			Gait.QUIET:
				anim.play("sneak")
			Gait.RUN:
				anim.play("run")
			_:
				anim.play("walk")
	else:
		anim.play("idle")


## 주인공만 늘 아주 희미하게 보인다. 주변이 소리로 밝으면 조금 더 또렷해진다.
func _update_visibility() -> void:
	var light := 1.0
	if SoundVision.current:
		light = SoundVision.current.light_at(global_position + Vector2(0.0, -12.0))
	var c := color()
	c.a = clampf(faint_alpha + 0.55 * light, faint_alpha, 1.0)
	if _flash > 0.0:
		c = c.lerp(SoundVision.COL_FLASH, 0.7)
		c.a = 1.0
	# 무적 시간에는 깜빡인다
	if invincible > 0.0 and not downed and fmod(invincible, 0.16) < 0.08:
		c.a *= 0.35
	sprite.self_modulate = c
