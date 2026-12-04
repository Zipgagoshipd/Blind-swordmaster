class_name StoryMotes
extends Node2D
## 흩어져 떠오르는 작은 빛 알갱이 (둔갑이 풀리거나 요괴가 흩어질 때). 다 사라지면 저절로 없어진다.

var _parts: Array[Dictionary] = []


## area 안에서 count 개를 띄운다. rise 는 위로 오르는 빠르기, life 는 사라지기까지 걸리는 시간.
func burst(area: Rect2, count: int, color: Color, rise := 22.0, life := 1.6) -> void:
	for i in count:
		_parts.append({
			"p": area.position + Vector2(randf() * area.size.x, randf() * area.size.y),
			"v": Vector2(randf_range(-8.0, 8.0), -rise * randf_range(0.5, 1.3)),
			"life": life * randf_range(0.6, 1.0),
			"age": 0.0,
			"col": color,
			"size": 1.0 if randf() < 0.7 else 2.0,
		})


func _process(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for m in _parts:
		m["age"] += delta
		if m["age"] < m["life"]:
			m["p"] += m["v"] * delta
			m["v"].x += randf_range(-20.0, 20.0) * delta
			keep.append(m)
	_parts = keep
	queue_redraw()


func _draw() -> void:
	for m in _parts:
		var k: float = 1.0 - m["age"] / m["life"]
		var s: float = m["size"]
		var c: Color = m["col"]
		draw_rect(Rect2(Vector2(m["p"]).round(), Vector2(s, s)), Color(c, c.a * k))
