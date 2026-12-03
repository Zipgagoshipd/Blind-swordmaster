class_name SlashTrail
extends Node2D
## 칼이 지나간 자리. 붓으로 휘두른 듯 굵기가 흔들리는 획으로 남았다가 사라진다.
##   초승달(베기): 앞끝이 먼저 휙 지나가고 뒤끝이 따라오며 가늘어진다. 바깥 가장자리에 밝은 날빛.
##   곧은 획(발도): 지나온 길을 따라 끝으로 갈수록 굵어지고, 가늘어지며 사라진다.

const SEGMENTS := 14

var color := SoundVision.COL_FLASH
var life := 0.13
var _age := 0.0
var _is_arc := true
var _radius := 14.0
var _facing := 1
var _to := Vector2.ZERO
var _width := 4.5


## 앞쪽으로 휘두른 초승달
func set_arc(center: Vector2, radius: float, facing: int, c: Color, seconds: float) -> void:
	global_position = center.round()
	_radius = radius
	_facing = facing
	_width = clampf(radius * 0.32, 3.0, 5.5)
	color = c
	life = seconds
	_is_arc = true


## 곧게 그은 획 (발도)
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
	if _is_arc:
		_draw_arc(t)
	else:
		_draw_streak(t)


func _draw_arc(t: float) -> void:
	var a0 := deg_to_rad(-80.0)
	var a1 := deg_to_rad(70.0)
	var head := lerpf(a0, a1, minf(1.0, t / 0.3))
	var tail := lerpf(a0, a1, pow(clampf((t - 0.12) / 0.88, 0.0, 1.0), 0.7))
	if head - tail < 0.03:
		return
	var fade := 1.0 - smoothstep(0.45, 1.0, t)
	var thin := 1.0 - 0.55 * t
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var echo := PackedVector2Array()
	for i in SEGMENTS + 1:
		var u := float(i) / SEGMENTS
		var a := lerpf(tail, head, u)
		var dir := Vector2(cos(a) * _facing, sin(a))
		# 머리 쪽이 굵고 꼬리 쪽은 붓을 뗀 듯 가늘다
		var w := _width * sin(PI * pow(u, 0.6)) * thin
		outer.append(dir * _radius)
		inner.append(dir * (_radius - w))
		echo.append(dir * (_radius - _width - 2.0))
	var body := Color(color, 0.6 * fade)
	var tail_c := Color(color, 0.15 * fade)
	for i in SEGMENTS:
		var u0 := float(i) / SEGMENTS
		var u1 := float(i + 1) / SEGMENTS
		var c0 := tail_c.lerp(body, u0)
		var c1 := tail_c.lerp(body, u1)
		draw_primitive(PackedVector2Array([outer[i], outer[i + 1], inner[i + 1], inner[i]]),
			PackedColorArray([c0, c1, c1, c0]), PackedVector2Array())
	draw_polyline(outer, Color(color.lightened(0.55), fade), 1.0)
	# 안쪽에 흐린 잔상 한 줄
	if t < 0.6:
		draw_polyline(echo.slice(SEGMENTS / 3), Color(color, 0.3 * fade), 1.0)


func _draw_streak(t: float) -> void:
	var fade := 1.0 - smoothstep(0.4, 1.0, t)
	var thin := 1.0 - 0.6 * t
	var along := _to.normalized()
	var side := Vector2(-along.y, along.x)
	for i in SEGMENTS:
		var u0 := float(i) / SEGMENTS
		var u1 := float(i + 1) / SEGMENTS
		# 시작은 가늘고 끝(칼이 멈춘 곳)으로 갈수록 굵다
		var w0 := 3.2 * pow(u0, 0.7) * thin
		var w1 := 3.2 * pow(u1, 0.7) * thin
		var p0 := _to * u0
		var p1 := _to * u1
		var c0 := Color(color, (0.15 + 0.5 * u0) * fade)
		var c1 := Color(color, (0.15 + 0.5 * u1) * fade)
		draw_primitive(PackedVector2Array([p0 - side * w0 * 0.5, p1 - side * w1 * 0.5, p1 + side * w1 * 0.5, p0 + side * w0 * 0.5]),
			PackedColorArray([c0, c1, c1, c0]), PackedVector2Array())
	draw_line(_to * (0.2 + 0.5 * t), _to, Color(color.lightened(0.55), fade), 1.0)
	# 칼바람: 위아래로 짧게 갈라진 줄
	if t < 0.5:
		var a := 0.35 * (1.0 - t * 2.0)
		draw_line(_to * 0.35 + side * 4.0, _to * 0.8 + side * 3.0, Color(color, a), 1.0)
		draw_line(_to * 0.5 - side * 4.0, _to * 0.9 - side * 3.0, Color(color, a), 1.0)
