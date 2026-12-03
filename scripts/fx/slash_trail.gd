class_name SlashTrail
extends Node2D
## 칼이 지나간 자리. 짧게 남았다가 사라진다.

var color := SoundVision.COL_FLASH
var life := 0.13
var _age := 0.0
var _is_arc := true
var _radius := 14.0
var _facing := 1
var _to := Vector2.ZERO


## 앞쪽으로 휘두른 초승달
func set_arc(center: Vector2, radius: float, facing: int, c: Color, seconds: float) -> void:
	global_position = center.round()
	_radius = radius
	_facing = facing
	color = c
	life = seconds
	_is_arc = true


## 곧게 그은 선 (발도)
func set_streak(from: Vector2, to: Vector2, c: Color, seconds: float) -> void:
	global_position = from.round()
	_to = (to - from).round()
	color = c
	life = seconds
	_is_arc = false


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / life
	var c := Color(color, 1.0 - t)
	if _is_arc:
		# 위에서 아래로 베어 내린 호. 시간이 갈수록 앞부분부터 지워진다.
		var a0 := deg_to_rad(-75.0)
		var a1 := deg_to_rad(65.0)
		var start := lerpf(a0, a1, t * 0.7)
		if _facing < 0:
			draw_arc(Vector2.ZERO, _radius, PI - a1, PI - start, 9, c, 2.0, false)
			draw_arc(Vector2.ZERO, _radius - 3.0, PI - a1 * 0.8, PI - start, 7, Color(c, c.a * 0.45), 1.0, false)
		else:
			draw_arc(Vector2.ZERO, _radius, start, a1, 9, c, 2.0, false)
			draw_arc(Vector2.ZERO, _radius - 3.0, start, a1 * 0.8, 7, Color(c, c.a * 0.45), 1.0, false)
	else:
		var thick := 2.0 if t < 0.4 else 1.0
		draw_line(Vector2.ZERO, _to, c, thick, false)
		draw_line(Vector2(0, -2), _to * 0.7 + Vector2(0, -2), Color(c, c.a * 0.4), 1.0, false)
