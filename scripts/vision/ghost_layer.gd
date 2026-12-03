class_name GhostLayer
extends Node2D
## 잔상: 소리가 난 순간의 모습을 잠깐 남겼다가 지운다.
## 적은 지금 있는 곳이 아니라 마지막으로 들린 곳에 보인다.

const POOL := 72
const GHOST_MATERIAL := preload("res://shaders/ghost_sprite.tres")

var _sprites: Array[Sprite2D] = []
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _colors: Array[Color] = []
var _next := 0


func _ready() -> void:
	_age.resize(POOL)
	_life.resize(POOL)
	_colors.resize(POOL)
	for i in POOL:
		var s := Sprite2D.new()
		s.material = GHOST_MATERIAL
		s.visible = false
		add_child(s)
		_sprites.append(s)


## 스프라이트의 지금 모습을 본떠 남긴다.
func snapshot(src: Sprite2D, color: Color, life := 1.2) -> void:
	if src == null or src.texture == null:
		return
	var s := _take(color, life)
	s.texture = src.texture
	s.hframes = src.hframes
	s.vframes = src.vframes
	s.frame = src.frame
	s.region_enabled = src.region_enabled
	s.region_rect = src.region_rect
	s.centered = src.centered
	s.offset = src.offset
	s.flip_h = src.flip_h
	s.global_position = src.global_position
	s.global_rotation = src.global_rotation
	s.global_scale = src.global_scale


## 그림 한 장을 그 자리에 남긴다 (가시, 큰 물체).
func stamp(tex: Texture2D, pos: Vector2, color: Color, life := 1.2) -> void:
	var s := _take(color, life)
	s.texture = tex
	s.hframes = 1
	s.vframes = 1
	s.frame = 0
	s.region_enabled = false
	s.centered = true
	s.offset = Vector2.ZERO
	s.flip_h = false
	s.global_position = pos
	s.global_rotation = 0.0
	s.global_scale = Vector2.ONE


func _take(color: Color, life: float) -> Sprite2D:
	var i := _next
	_next = (_next + 1) % POOL
	_age[i] = 0.0
	_life[i] = life * Settings.afterimage_scale()
	_colors[i] = color
	var s := _sprites[i]
	s.visible = true
	s.self_modulate = color
	return s


func _process(delta: float) -> void:
	for i in POOL:
		var s := _sprites[i]
		if not s.visible:
			continue
		_age[i] += delta
		var t := _age[i] / _life[i]
		if t >= 1.0:
			s.visible = false
			continue
		var c := _colors[i]
		# 처음엔 또렷하게, 끝에서 빠르게 사라진다
		c.a = pow(1.0 - t, 1.3)
		s.self_modulate = c
