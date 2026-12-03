class_name GameCamera
extends Camera2D
## 플레이어를 따라가는 카메라. 보는 방향으로 조금 앞을 비춘다.

@export var follow_speed := 6.0     ## 클수록 빨리 따라붙는다
@export var look_ahead := 28.0      ## 보는 쪽으로 미리 비추는 거리
@export var look_ahead_speed := 2.5
@export var vertical_offset := -18.0

var stage: Stage
var _look := 0.0
var _shake := 0.0      ## 흔들림 세기 (픽셀)


func setup(owner_stage: Stage, map: LevelMap) -> void:
	stage = owner_stage
	var size := map.pixel_size()
	limit_left = 0
	limit_top = 0
	limit_right = int(size.x)
	limit_bottom = int(size.y)
	snap_to_target()


func snap_to_target() -> void:
	global_position = _target_point().round()
	reset_smoothing()


func _physics_process(delta: float) -> void:
	if stage == null:
		return
	var targets := stage.camera_targets()
	if targets.size() == 1:
		_look = lerpf(_look, targets[0].facing * look_ahead, 1.0 - exp(-delta * look_ahead_speed))
	else:
		_look = lerpf(_look, 0.0, 1.0 - exp(-delta * look_ahead_speed))
	var next := global_position.lerp(_target_point(), 1.0 - exp(-delta * follow_speed))
	global_position = next.round()
	_update_shake(delta)


## 흔들림을 더한다. 여러 번 겹쳐도 너무 커지지 않게 막는다.
func add_shake(amount: float) -> void:
	_shake = minf(_shake + amount, 7.0)


func _update_shake(delta: float) -> void:
	if _shake <= 0.05:
		offset = Vector2.ZERO
		_shake = 0.0
		return
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * _shake
	offset = offset.round()
	_shake = move_toward(_shake, 0.0, delta * (10.0 + _shake * 6.0))


func _target_point() -> Vector2:
	if stage == null:
		return global_position
	var targets := stage.camera_targets()
	if targets.is_empty():
		return global_position
	var sum := Vector2.ZERO
	for p in targets:
		sum += p.global_position
	return sum / targets.size() + Vector2(_look, vertical_offset)
