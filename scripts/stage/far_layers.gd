class_name FarLayers
extends Node2D
## 먼 배경 몇 겹. 카메라보다 느리게 움직이고 가로로 되풀이된다 (종루는 세로로도).
## 지형처럼 가림막 아래에 그려져서 소리가 닿을 때만 희미하게 드러난다.
## 그림은 tools/gen_far.py 가 만든다: assets/sprites/far_<테마>_<번호>.png (0 이 가장 멀다)

## 테마마다 겹: 카메라를 따라 움직이는 정도(0 은 화면에 붙음, 1 은 땅과 같이), 화면 위에서 그림 윗끝까지
## (카메라가 기준점에 있을 때), 세로로도 되풀이하나
const LAYERS := {
	"bamboo": [[Vector2(0.08, 0.05), -112.0, false], [Vector2(0.3, 0.14), -104.0, false]],
	"village": [[Vector2(0.08, 0.05), -112.0, false], [Vector2(0.3, 0.14), -104.0, false]],
	"temple": [[Vector2(0.08, 0.05), -112.0, false], [Vector2(0.3, 0.14), -104.0, false]],
	"tower": [[Vector2(0.25, 0.25), 0.0, true], [Vector2(0.55, 0.55), 0.0, true]],
}

var _layers: Array[Dictionary] = []
var _anchor := Vector2.ZERO


## anchor: 이 자리를 카메라가 비출 때 그림이 정해 둔 높이에 놓인다 (보통 시작 자리)
func setup(theme: String, anchor: Vector2) -> void:
	_anchor = anchor
	_layers.clear()
	var specs: Array = LAYERS.get(theme, [])
	for k in specs.size():
		var path := "res://assets/sprites/far_%s_%d.png" % [theme, k]
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var img := tex.get_image()
		var spec: Array = specs[k]
		_layers.append({
			"tex": tex,
			"factor": spec[0],
			"y0": spec[1],
			"repeat_y": spec[2],
			# 그림 아래끝 색: 그 아래를 같은 색으로 이어 칠한다
			"below": img.get_pixel(0, img.get_height() - 1),
		})
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var view := get_viewport_rect().size
	var center := cam.get_screen_center_position()
	var screen := Rect2(center - view * 0.5, view)
	for layer in _layers:
		var tex: Texture2D = layer["tex"]
		var size := tex.get_size()
		var factor: Vector2 = layer["factor"]
		# 카메라가 기준점에서 d 만큼 가면 그림은 화면에서 factor * d 만큼만 움직인다
		var origin := (screen.position + Vector2(0.0, layer["y0"]) - (center - _anchor) * factor).round()
		var x0 := origin.x - ceilf((origin.x - screen.position.x) / size.x) * size.x
		var y0 := origin.y
		if layer["repeat_y"]:
			y0 = origin.y - ceilf((origin.y - screen.position.y) / size.y) * size.y
		var y := y0
		while y < screen.end.y:
			var x := x0
			while x < screen.end.x:
				draw_texture(tex, Vector2(x, y))
				x += size.x
			if not layer["repeat_y"]:
				break
			y += size.y
		var bottom := y0 + size.y
		var below: Color = layer["below"]
		if not layer["repeat_y"] and bottom < screen.end.y and below.a > 0.0:
			draw_rect(Rect2(screen.position.x, bottom, view.x, screen.end.y - bottom), below)
