class_name ImpactFlash
extends Node2D
## 맞은 자리에 번쩍이는 별빛: 네 갈래 빛살과 짧은 사선, 가운데 한 점.
## ring 이면 둥근 고리가 퍼져 나간다 (칼끼리 받아친 순간).

var color := SoundVision.COL_FLASH
var life := 0.14
var size := 7.0
var ring := false
var _age := 0.0
var _angle := 0.0


func setup(at: Vector2, c: Color, s: float, with_ring: bool) -> void:
	global_position = at.round()
	color = c
	size = s
	ring = with_ring
	life = 0.24 if ring else 0.14
	_angle = randf_range(-0.35, 0.35)


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / life
	var a := 1.0 - t
	var reach := size * (0.6 + 0.6 * sqrt(t))
	var bright := Color(color.lightened(0.6), a)
	for k in 4:
		var d := Vector2.from_angle(_angle + k * PI * 0.5)
		draw_line(d, d * reach * (1.0 if k % 2 == 0 else 0.65), bright, 1.0)
	for k in 4:
		var d := Vector2.from_angle(_angle + PI * 0.25 + k * PI * 0.5)
		draw_line(d * 2.0, d * reach * 0.42, Color(color, a * 0.6), 1.0)
	if t < 0.35:
		draw_rect(Rect2(Vector2(-1, -1), Vector2(3, 3)), bright)
	if ring:
		draw_arc(Vector2.ZERO, 3.0 + size * 2.2 * sqrt(t), 0.0, TAU, 24, Color(color, a * 0.85), 1.0)
