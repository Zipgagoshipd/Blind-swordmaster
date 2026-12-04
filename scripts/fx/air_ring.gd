class_name AirRing
extends Node2D
## 공중 점프 때 발밑에 납작하게 퍼지는 바람 고리. 가림막 위에 그려서 어둠 속에서도 보인다.

const LIFE := 0.22

var color := SoundVision.COL_P1
var _age := 0.0


func setup(at: Vector2, c: Color) -> void:
	global_position = at.round()
	color = c


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / LIFE
	var rx := 4.0 + 9.0 * sqrt(t)
	var ry := 1.0 + 2.0 * sqrt(t)
	var pts := PackedVector2Array()
	for k in 17:
		var a := TAU * k / 16.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry + 1.0).round())
	draw_polyline(pts, Color(color, 1.0 - t), 1.0)
	# 아래로 흩어지는 짧은 바람 줄 둘
	var drop := 2.0 + 6.0 * t
	draw_line(Vector2(-3, 2 + drop * 0.5), Vector2(-4, 4 + drop), Color(color, 0.6 * (1.0 - t)), 1.0)
	draw_line(Vector2(3, 2 + drop * 0.5), Vector2(4, 4 + drop), Color(color, 0.6 * (1.0 - t)), 1.0)
