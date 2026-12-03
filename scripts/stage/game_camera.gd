class_name GameCamera
extends Camera2D
## 플레이어를 따라가는 카메라. 보는 방향으로 조금 앞을 비춘다.

@export var follow_speed := 6.0     ## 클수록 빨리 따라붙는다
@export var look_ahead := 28.0      ## 보는 쪽으로 미리 비추는 거리
@export var look_ahead_speed := 2.5
@export var vertical_offset := -18.0

var stage: Stage
var _look := 0.0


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
