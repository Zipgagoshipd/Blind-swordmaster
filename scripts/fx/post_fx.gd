class_name PostFx
extends CanvasLayer
## 화면 마무리 층 (shaders/post_fx.gdshader). 게임 화면 위, HUD 아래에 놓는다.
## 큰 소리나 받아치기 순간에 kick() 하면 색이 잠깐 갈라졌다가 돌아온다.

const SHADER := preload("res://shaders/post_fx.gdshader")
const LAYER := 4
const SETTLE := 3.5      ## 갈라진 색이 돌아오는 빠르기 (초당)

static var current: PostFx

var _rect: ColorRect
var _mat: ShaderMaterial
var _aberration := 0.0


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


## 색 갈라짐을 더한다 (0..1). 겹쳐도 1을 넘지 않는다.
func kick(amount: float) -> void:
	_aberration = minf(1.0, _aberration + amount)


func _process(delta: float) -> void:
	# 멈춤(히트스톱) 동안은 delta 가 0 이라 갈라진 채로 멈춰 있다
	_aberration = move_toward(_aberration, 0.0, delta * SETTLE * maxf(_aberration, 0.25))
	_mat.set_shader_parameter("aberration", _aberration)
