class_name SilkGhost
extends Node2D
## 거미줄 잔상: 거미가 드러날 때 천장까지 이어진 줄도 같이 잠깐 보인다.

var _to := Vector2.ZERO
var _color := Color.WHITE
var _life := 1.0
var _age := 0.0


## from 에서 to 까지 줄을 긋고 life 초 동안 흐려진다.
func setup(from: Vector2, to: Vector2, color: Color, life: float) -> void:
	global_position = from.round()
	_to = (to - from).round()
	_color = color
	_life = maxf(0.05, life * Settings.afterimage_scale())


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := _color.a * (1.0 - _age / _life)
	draw_line(Vector2.ZERO, _to, Color(_color, a * 0.8), 1.0)
	# 줄이 천장에 붙은 자리
	draw_rect(Rect2(-1, -1, 3, 1), Color(_color, a))
