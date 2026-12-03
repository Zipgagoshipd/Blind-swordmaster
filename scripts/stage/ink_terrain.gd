class_name InkTerrain
extends Node2D
## 땅과 발판. 타일을 깔지 않고 셰이더(shaders/terrain.gdshader)가 칸 지도를 읽어 픽셀마다 그린다.
## 풀, 돌, 뿌리, 발판 모양 같은 장식은 assets/tiles/ground_<테마>.png 에서 골라 면을 따라 붙인다.
## 지형보다 앞(z 100)의 가림막이 이 밝기를 읽어 소리가 닿은 곳만 드러낸다.

const SHADER := preload("res://shaders/terrain.gdshader")
const THEME_INDEX := {"bamboo": 0, "village": 1, "temple": 2, "tower": 3}
## 테마마다: 장식 빈도(윗면 위, 윗면 속, 천장 아래), 모서리 반지름, 붓선이 흔들리는 정도
const LOOK := {
	"bamboo": {"density": Vector3(0.8, 0.5, 0.5), "corner": 4.0, "rough": 1.0},
	"village": {"density": Vector3(0.55, 0.4, 0.3), "corner": 3.0, "rough": 1.0},
	"temple": {"density": Vector3(0.45, 0.45, 0.35), "corner": 2.0, "rough": 0.3},
	"tower": {"density": Vector3(0.3, 0.4, 0.5), "corner": 1.0, "rough": 0.0},
}
const MARGIN := 64.0   ## 맵 바깥으로 더 칠하는 폭 (화면 끝이 비지 않게)

var _size := Vector2.ZERO


func setup(map: LevelMap, theme: String) -> void:
	var img := Image.create_empty(map.width, map.height, false, Image.FORMAT_RG8)
	for y in map.height:
		for x in map.width:
			var i := y * map.width + x
			img.set_pixel(x, y, Color(map.solid[i], map.oneway[i], 0.0))
	var look: Dictionary = LOOK.get(theme, LOOK["bamboo"])
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("cells", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("bits", load("res://assets/tiles/ground_%s.png" % theme))
	mat.set_shader_parameter("grid_size", Vector2(map.width, map.height))
	mat.set_shader_parameter("theme", THEME_INDEX.get(theme, 0))
	mat.set_shader_parameter("density", look["density"])
	mat.set_shader_parameter("corner", look["corner"])
	mat.set_shader_parameter("rough", look["rough"])
	material = mat
	_size = map.pixel_size()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-Vector2.ONE * MARGIN, _size + Vector2.ONE * MARGIN * 2.0), Color.WHITE)
