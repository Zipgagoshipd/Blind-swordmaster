class_name DriftLayer
extends Node2D
## 바람에 떠도는 것들: 대숲은 뒤집히며 떨어지는 댓잎, 마을은 감잎, 절은 솔잎, 종루는 떠오르는 먼지.
## 가림막 아래에 그려서 소리가 지나갈 때만 언뜻 보인다.
## 화면 둘레를 벗어나면 반대편에서 다시 나와서 화면 안에 늘 같은 수만큼 떠 있다.

const MARGIN := 12.0
## 테마마다: 개수, 흘러가는 속도, 좌우로 흔들리는 폭, 모양, 밝기
const KINDS := {
	"bamboo": {"count": 22, "drift": Vector2(-7.0, 15.0), "sway": 9.0, "shape": "leaf", "lum": 0.75},
	"village": {"count": 14, "drift": Vector2(-5.0, 11.0), "sway": 8.0, "shape": "leaf", "lum": 0.7},
	"temple": {"count": 16, "drift": Vector2(-4.0, 7.0), "sway": 6.0, "shape": "needle", "lum": 0.7},
	"tower": {"count": 28, "drift": Vector2(1.5, -2.5), "sway": 2.5, "shape": "mote", "lum": 0.6},
}

var _kind: Dictionary = {}
var _pos := PackedVector2Array()
var _phase := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _t := 0.0


func _init() -> void:
	z_index = 4


func setup(theme: String) -> void:
	_kind = KINDS.get(theme, {})
	if _kind.is_empty():
		return
	var view := _view_rect()
	for i in int(_kind["count"]):
		_pos.append(view.position + Vector2(randf() * view.size.x, randf() * view.size.y))
		_phase.append(randf() * TAU)
		_speed.append(randf_range(0.6, 1.4))


func _process(delta: float) -> void:
	if _kind.is_empty():
		return
	_t += delta
	var view := _view_rect().grow(MARGIN)
	var drift: Vector2 = _kind["drift"]
	var sway: float = _kind["sway"]
	for i in _pos.size():
		var s := _speed[i]
		var p := _pos[i] + (drift * s + Vector2(cos(_t * 1.7 * s + _phase[i]) * sway, 0.0)) * delta
		# 화면 둘레를 벗어나면 반대편으로
		p.x = view.position.x + fposmod(p.x - view.position.x, view.size.x)
		p.y = view.position.y + fposmod(p.y - view.position.y, view.size.y)
		_pos[i] = p
	queue_redraw()


func _draw() -> void:
	if _kind.is_empty():
		return
	var lum: float = _kind["lum"]
	var c := Color(lum, lum, lum)
	for i in _pos.size():
		var p := _pos[i].round()
		var turn := sin(_t * 2.3 * _speed[i] + _phase[i])
		match _kind["shape"]:
			"leaf":
				# 잎이 뒤집히며 떨어진다: 비스듬히, 반대로 비스듬히, 납작하게
				if turn > 0.45:
					draw_rect(Rect2(p, Vector2(1, 1)), c)
					draw_rect(Rect2(p + Vector2(1, 1), Vector2(2, 1)), c)
				elif turn < -0.45:
					draw_rect(Rect2(p + Vector2(0, 1), Vector2(2, 1)), c)
					draw_rect(Rect2(p + Vector2(2, 0), Vector2(1, 1)), c)
				else:
					draw_rect(Rect2(p, Vector2(3, 1)), c)
			"needle":
				draw_rect(Rect2(p, Vector2(2, 1) if turn > 0.0 else Vector2(1, 2)), c)
			_:
				# 먼지는 빛을 받았다 잃었다 하며 반짝인다
				var v := lum * (0.45 + 0.55 * absf(turn))
				draw_rect(Rect2(p, Vector2.ONE), Color(v, v, v))


func _view_rect() -> Rect2:
	var vp := get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
