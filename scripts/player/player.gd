@abstract
class_name Player
extends CharacterBody2D
## 주인공 공통: 이동, 점프, 조용히 걷기, 달리기, 발소리, 희미하게 보이는 모습.
## 검객(Swordsman)과 무녀(Miko)가 물려받아 공격/막기/소리/특수기를 채운다.

## 발소리 크기를 정하는 걸음 단계
enum Gait { QUIET, WALK, RUN }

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
@export var apex_gravity_mult := 0.6 ## 꼭대기에서 점프 키를 누르고 있으면 잠깐 떠 있다
@export var max_fall_speed := 420.0
@export var jump_speed := 330.0
@export var jump_cut_mult := 0.45    ## 점프 키를 일찍 떼면 상승 속도에 곱함
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

@export_group("보이기")
@export var faint_alpha := 0.38      ## 아무 소리도 없을 때의 희미한 정도

var input: InputSlot
var facing := 1
var gait := Gait.WALK
var on_oneway := false
var last_safe_position := Vector2.ZERO
var control_lock := 0.0              ## 잠깐 조작을 막는 시간 (피격 등)

var _coyote := 0.0
var _jump_buffer := 0.0
var _move_hold := 0.0
var _jump_held := false
var _was_on_floor := false
var _fall_speed_peak := 0.0
var _drop_timer := 0.0
var _safe_timer := 0.0
var _step_dist := 0.0
var _prev_x := 0.0

@onready var sprite: Sprite2D = $Sprite
var anim: SheetAnimator


func _ready() -> void:
	anim = SheetAnimator.new(sprite, animation_table())
	anim.play("idle")
	last_safe_position = global_position
	_prev_x = global_position.x


## 공격, 막기, 소리, 특수기 입력 처리 (매 물리 프레임, 이동보다 먼저)
@abstract func handle_actions(delta: float) -> void

## 동작 중이면 그 애니메이션 이름, 아니면 ""
@abstract func action_animation() -> String


## 행 번호는 tools/gen_characters.py 와 같아야 한다. 자식이 동작 애니메이션을 더한다.
func animation_table() -> Dictionary:
	return {
		"idle": {"row": 0, "frames": 4, "fps": 5.0, "loop": true},
		"walk": {"row": 1, "frames": 6, "fps": 10.0, "loop": true},
		"run": {"row": 2, "frames": 6, "fps": 13.0, "loop": true},
		"jump": {"row": 3, "frames": 3, "fps": 1.0, "loop": false},
		"sneak": {"row": 10, "frames": 6, "fps": 7.0, "loop": true},
	}


## 소리 채널 (1P 청백, 2P 연보라)
func channel() -> int:
	return SoundVision.Ch.P1 if player_index == 0 else SoundVision.Ch.P2


func _physics_process(delta: float) -> void:
	if input == null:
		return
	_tick_timers(delta)
	handle_actions(delta)
	var dir := _move_input()
	_horizontal(dir, delta)
	_vertical(delta)
	_corner_correction(delta)
	var vy_before := velocity.y
	move_and_slide()
	_after_move(vy_before)
	_pick_animation(dir)
	anim.update(delta)


func _process(_delta: float) -> void:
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
	_drop_timer = maxf(0.0, _drop_timer - delta)
	if _drop_timer <= 0.0 and not get_collision_mask_value(2):
		set_collision_mask_value(2, true)
	if is_on_floor():
		_coyote = coyote_time
	else:
		_coyote = maxf(0.0, _coyote - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if control_lock <= 0.0 and input.just_pressed("jump"):
		_jump_buffer = jump_buffer_time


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
	elif _move_hold >= run_after:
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


## 자식이 공격 중 감속 같은 걸 줄 때 덮어쓴다.
func move_speed_scale() -> float:
	return 1.0


## 자식이 공격 중 뒤돌기 금지 등에 쓴다.
func can_turn() -> bool:
	return control_lock <= 0.0


## 자식이 공격 중 점프 금지 등에 쓴다.
func can_jump() -> bool:
	return control_lock <= 0.0


func _vertical(delta: float) -> void:
	var g := gravity
	if velocity.y > 0.0:
		g *= fall_gravity_mult
	elif absf(velocity.y) < 40.0 and input.pressed("jump"):
		g *= apex_gravity_mult
	velocity.y = minf(velocity.y + g * delta, max_fall_speed)

	# 점프: 버퍼에 눌린 게 있고 땅(또는 코요테 시간) 위면 뛴다
	if _jump_buffer > 0.0 and _coyote > 0.0 and can_jump():
		if input.is_quiet() and on_oneway and is_on_floor():
			_drop_through()
		else:
			velocity.y = -jump_speed
			_jump_held = true
			make_noise(1.5, 0.4, 0.15, "jump", -10.0)
		_jump_buffer = 0.0
		_coyote = 0.0
	# 가변 점프: 일찍 떼면 낮게
	if _jump_held and not input.pressed("jump"):
		if velocity.y < 0.0:
			velocity.y *= jump_cut_mult
		_jump_held = false
	if velocity.y >= 0.0:
		_jump_held = false


## 조용히 걷기 + 점프: 발판 아래로 내려간다.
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
	# 안전한 땅 위치를 기억해 두었다가 떨어지면 돌아온다
	if on_floor:
		_safe_timer += get_physics_process_delta_time()
		if _safe_timer > 0.25 and is_safe_ground():
			last_safe_position = global_position
			_safe_timer = 0.0


## 걸은 거리만큼 발소리. 달리면 크고, 조용히 걸으면 거의 없다.
func _footsteps(on_floor: bool) -> void:
	var info: Dictionary = STEP[gait]
	var stride: float = info["stride"]
	if on_floor and absf(velocity.x) > 8.0:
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


## 자식이 가시 옆 같은 곳을 걸러낸다.
func is_safe_ground() -> bool:
	return true


## 소리를 낸다: 음파(보이는 것, 적이 듣는 것)와 실제 소리를 함께.
func make_noise(radius: float, power: float, hear: float, sound := "", db := 0.0,
		reveals_hidden := false, at := Vector2.INF) -> void:
	var pos := global_position + Vector2(0.0, -6.0) if at == Vector2.INF else at
	if SoundVision.current:
		SoundVision.current.emit(pos, channel(), radius, power, hear, self, reveals_hidden)
	if sound != "":
		Sfx.play_at(sound, pos, db, randf_range(0.95, 1.05))


func _pick_animation(dir: float) -> void:
	sprite.flip_h = facing < 0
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
	var c := SoundVision.channel_color(channel())
	c.a = clampf(faint_alpha + 0.55 * light, faint_alpha, 1.0)
	sprite.self_modulate = c


## 맵 밖으로 떨어졌을 때 마지막 안전한 땅으로 돌려놓는다.
func return_to_safe_ground() -> void:
	global_position = last_safe_position
	velocity = Vector2.ZERO
	_fall_speed_peak = 0.0
