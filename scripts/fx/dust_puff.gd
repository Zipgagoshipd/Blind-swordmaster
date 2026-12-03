class_name DustPuff
extends Node2D
## 발밑에서 이는 흙먼지. 땅처럼 가림막 아래에 회색으로 그려서 소리가 비출 때만 보인다.

const DRAG := 5.0

var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _size := PackedInt32Array()
var _age := 0.0
var _max_life := 0.0


func _init() -> void:
	z_index = 5


func burst(at: Vector2, amount: int, dir: float) -> void:
	global_position = at.round()
	for i in amount:
		var side := dir if dir != 0.0 else (-1.0 if i % 2 == 0 else 1.0)
		_pos.append(Vector2(side * randf_range(0.0, 3.0), -1.0))
		_vel.append(Vector2(side * randf_range(20.0, 55.0), -randf_range(6.0, 22.0)))
		var l := randf_range(0.3, 0.6)
		_life.append(l)
		_size.append(2 if randf() < 0.35 else 1)
		_max_life = maxf(_max_life, l)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _max_life:
		queue_free()
		return
	for i in _pos.size():
		var v := _vel[i]
		v *= 1.0 - DRAG * delta
		v.y -= 6.0 * delta   # 먼지는 천천히 떠오른다
		_vel[i] = v
		_pos[i] += v * delta
	queue_redraw()


func _draw() -> void:
	for i in _pos.size():
		if _age >= _life[i]:
			continue
		var t := _age / _life[i]
		var v := 0.55 * (1.0 - t)
		var s := _size[i] if t < 0.6 else 1
		draw_rect(Rect2(_pos[i].round(), Vector2(s, s)), Color(v, v, v))
