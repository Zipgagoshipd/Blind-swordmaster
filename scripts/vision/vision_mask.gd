class_name VisionMask
extends Node2D
## 화면을 덮는 가림막. 셰이더가 소리 밝기로 그 아래 그려진 월드를 가리고 윤곽 색을 정한다.
## z_index 가 이보다 낮은 것(지형, 배경)은 가려지고, 높은 것(주인공, 잔상, 불꽃)은 위에 그려진다.

const SHADER := preload("res://shaders/vision_mask.gdshader")

var rect_size := Vector2(384, 244)


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat


func resize_to(s: Vector2) -> void:
	if s != rect_size:
		rect_size = s
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, rect_size), Color.WHITE)
