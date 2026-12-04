class_name StoryActor
extends Sprite2D
## 이야기 장면의 인물 하나. 그림표(StoryCast)대로 동작을 돌리고, 정한 자리까지 걸어간다.
## 먹선 장면에서는 소리가 닿은 만큼만 드러난다 (게임 속 검객과 같은 방식).

const INK := preload("res://shaders/ink_sprite.tres")
const TINT := preload("res://shaders/story_tint.gdshader")

var kind := ""
var anim: SheetAnimator
var moving := false
var fade := 1.0                  ## 1 이면 다 보이고 0 이면 안 보인다
var fade_speed := 0.0            ## 0 이 아니면 fade 가 이 빠르기로 fade_to 를 따라간다
var fade_to := 1.0

var _ink := false
var _ink_color := Color.WHITE
var _ink_floor := 0.0
var _target_x := 0.0
var _speed := 0.0
var _end_anim := ""


static func make(kind_name: String) -> StoryActor:
	var info := StoryCast.info(kind_name)
	var a := StoryActor.new()
	a.kind = kind_name
	a.texture = load(info["sheet"])
	var frame: Vector2i = info["frame"]
	a.hframes = int(a.texture.get_width() / frame.x)
	a.vframes = int(a.texture.get_height() / frame.y)
	# 칸 한가운데가 position 에 오므로, 발바닥이 position 에 오게 올린다
	a.offset = Vector2(0.0, frame.y * 0.5 - float(info["feet"]))
	a.anim = SheetAnimator.new(a, info["anims"])
	if info.has("tint"):
		var mat := ShaderMaterial.new()
		mat.shader = TINT
		var t: Array = info["tint"]
		mat.set_shader_parameter("body_dark", t[0])
		mat.set_shader_parameter("body_light", t[1])
		mat.set_shader_parameter("inner_line", t[2])
		mat.set_shader_parameter("outline", t[3])
		a.material = mat
	return a


func play(anim_name: String, restart := false) -> void:
	anim.play(anim_name, restart)


## 오른쪽을 보면 1, 왼쪽을 보면 -1 (그림은 모두 오른쪽을 본다)
func set_face(dir: int) -> void:
	flip_h = dir < 0


## 먹선 장면: 소리가 닿으면 color 로 드러나고, 소리가 없을 때도 floor 만큼은 남는다
func make_ink(color: Color, floor_light: float) -> void:
	_ink = true
	_ink_color = color
	_ink_floor = floor_light
	material = INK


## x 까지 걷는다. 닿으면 end_anim 으로 바꾼다.
func walk_to(x: float, speed: float, walk_anim := "walk", end_anim := "stand") -> void:
	_target_x = x
	_speed = speed
	_end_anim = end_anim
	moving = not is_equal_approx(position.x, x)
	if moving:
		set_face(1 if x > position.x else -1)
		play(walk_anim)
	elif end_anim != "":
		play(end_anim)


func _process(delta: float) -> void:
	anim.update(delta)
	if moving:
		position.x = move_toward(position.x, _target_x, _speed * delta)
		if is_equal_approx(position.x, _target_x):
			moving = false
			if _end_anim != "":
				play(_end_anim)
	if fade_speed > 0.0:
		fade = move_toward(fade, fade_to, fade_speed * delta)
	if _ink:
		var light := 0.0
		if SoundVision.current:
			light = SoundVision.current.light_at(position + Vector2(0.0, -14.0))
		self_modulate = Color(_ink_color, clampf(_ink_floor + light * 0.9, 0.0, 1.0) * fade)
	else:
		self_modulate.a = fade
