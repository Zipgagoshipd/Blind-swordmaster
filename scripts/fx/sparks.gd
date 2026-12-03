class_name Sparks
extends Node2D
## 한 번 튀고 사라지는 픽셀 불꽃 묶음

const GRAVITY := 300.0

var color := SoundVision.COL_FLASH
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _age := 0.0
var _max_life := 0.0


func burst(at: Vector2, c: Color, count: int, dir: Vector2, speed: float) -> void:
	global_position = at.round()
	color = c
	for i in count:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.35, 1.0) * speed
		if dir != Vector2.ZERO:
			v = (dir.normalized() * speed * randf_range(0.45, 1.15)).rotated(randf_range(-0.75, 0.75))
		_pos.append(Vector2.ZERO)
		_vel.append(v + Vector2(0.0, -35.0))
		var l := randf_range(0.16, 0.4)
		_life.append(l)
		_max_life = maxf(_max_life, l)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _max_life:
		queue_free()
		return
	for i in _pos.size():
		var v := _vel[i]
		v.y += GRAVITY * delta
		v *= 1.0 - 2.5 * delta
		_vel[i] = v
		_pos[i] += v * delta
	queue_redraw()


func _draw() -> void:
	for i in _pos.size():
		if _age >= _life[i]:
			continue
		var t := _age / _life[i]
		var c := color
		c.a = 1.0 - t * t
		var p := _pos[i].round()
		draw_rect(Rect2(p, Vector2.ONE), c)
		# 날아가는 쪽 반대로 꼬리 한 칸
		if t < 0.5 and _vel[i].length() > 40.0:
			var tail := (p - _vel[i].normalized() * 1.5).round()
			draw_rect(Rect2(tail, Vector2.ONE), Color(c, c.a * 0.5))
