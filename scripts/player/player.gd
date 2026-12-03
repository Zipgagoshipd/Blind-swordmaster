class_name Player
extends CharacterBody2D
## 주인공 공통: 이동, 점프, 조용히 걷기, 달리기, 애니메이션.
## 검객과 무녀가 이 클래스를 물려받아 공격/막기/소리/특수기만 바꾼다.

signal jumped
signal landed(fall_speed: float)

## 발소리 크기를 정하는 걸음 단계
enum Gait { QUIET, WALK, RUN }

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

@onready var sprite: Sprite2D = $Sprite
var anim: SheetAnimator


func _ready() -> void:
	anim = SheetAnimator.new(sprite, animation_table())
	anim.play("idle")
	last_safe_position = global_position


## 자식이 덮어쓴다. 행 번호는 tools/gen_characters.py 와 같아야 한다.
func animation_table() -> Dictionary:
	return {
		"idle": {"row": 0, "frames": 4, "fps": 5.0, "loop": true},
		"walk": {"row": 1, "frames": 6, "fps": 10.0, "loop": true},
		"run": {"row": 2, "frames": 6, "fps": 13.0, "loop": true},
		"jump": {"row": 3, "frames": 3, "fps": 1.0, "loop": false},
		"sneak": {"row": 10, "frames": 6, "fps": 7.0, "loop": true},
	}


func _physics_process(delta: float) -> void:
	if input == null:
		return
	var dir := _move_input()
	_tick_timers(delta)
	_horizontal(dir, delta)
	_vertical(delta)
	_corner_correction(delta)
	var vy_before := velocity.y
	move_and_slide()
	_after_move(vy_before)
	_pick_animation(dir)
	anim.update(delta)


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
	var quiet := input.is_quiet()
	if dir != 0.0:
		if signf(dir) == facing:
			_move_hold += delta
		else:
			_move_hold = 0.0
		facing = int(signf(dir))
	else:
		_move_hold = 0.0
	if quiet:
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
			jumped.emit()
		_jump_buffer = 0.0
		_coyote = 0.0
	# 가변 점프: 일찍 떼면 낮게
	if _jump_held and not input.pressed("jump"):
		if velocity.y < 0.0:
			velocity.y *= jump_cut_mult
		_jump_held = false
	if velocity.y >= 0.0:
		_jump_held = false


## 자식이 공격 중 점프 금지 등에 쓴다.
func can_jump() -> bool:
	return control_lock <= 0.0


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
		landed.emit(_fall_speed_peak)
		_fall_speed_peak = 0.0
	_was_on_floor = on_floor
	# 안전한 땅 위치를 기억해 두었다가 떨어지면 돌아온다
	if on_floor:
		_safe_timer += get_physics_process_delta_time()
		if _safe_timer > 0.25 and is_safe_ground():
			last_safe_position = global_position
			_safe_timer = 0.0


## 자식이 가시 옆 같은 곳을 걸러낸다.
func is_safe_ground() -> bool:
	return true


func _pick_animation(dir: float) -> void:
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
	sprite.flip_h = facing < 0


## 맵 밖으로 떨어졌을 때 마지막 안전한 땅으로 돌려놓는다.
func return_to_safe_ground() -> void:
	global_position = last_safe_position
	velocity = Vector2.ZERO
	_fall_speed_peak = 0.0
