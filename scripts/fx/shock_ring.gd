class_name ShockRing
extends Node2D
## 대왕 요괴가 내려찍은 자리에서 바닥을 타고 양쪽으로 퍼지는 충격. 땅에 붙어 있으면 맞고, 뛰어넘거나 막으면 괜찮다.

const COL := Color("ff5a2e")

var speed := 170.0
var max_radius := 260.0
var source: Node2D        ## 막기 방향을 정할 때 쓰는 공격자 (대왕 요괴)
var _r := 0.0
var _hit := {}


func _physics_process(delta: float) -> void:
	_r += speed * delta
	if _r > max_radius:
		queue_free()
		return
	if Stage.current:
		for p in Stage.current.players:
			if p.downed or _hit.has(p) or not p.is_on_floor():
				continue
			var dx := absf(p.global_position.x - global_position.x)
			if absf(dx - _r) < 7.0 and absf(p.global_position.y - global_position.y) < 8.0:
				_hit[p] = true
				var from := Vector2(global_position.x, p.global_position.y - 10.0)
				p.receive_attack(source if is_instance_valid(source) else self, 1, from)
	queue_redraw()


func _draw() -> void:
	var a := clampf(1.0 - _r / max_radius, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		var x := roundf(side * _r)
		draw_rect(Rect2(x - 1, -9, 2, 9), Color(COL, a))
		for k in range(1, 4):
			var tx := roundf(side * (_r - k * 6.0))
			draw_rect(Rect2(tx, -2 - (3 - k), 1, 2), Color(COL, a * (0.6 - k * 0.15)))
