class_name SheetAnimator
extends RefCounted
## 스프라이트 시트의 한 줄을 애니메이션 하나로 돌린다.
## 표 형식: {"이름": {"row": 행, "frames": 장수, "fps": 초당, "loop": 반복, "start": 시작 칸(없으면 0)}}

signal finished(anim_name: String)

var sprite: Sprite2D
var table: Dictionary
var current := ""
var index := 0
var speed_scale := 1.0
var done := false
var _time := 0.0


func _init(target: Sprite2D, anims: Dictionary) -> void:
	sprite = target
	table = anims


func play(anim_name: String, restart := false) -> void:
	if anim_name == current and not restart:
		return
	if not table.has(anim_name):
		push_error("없는 애니메이션: %s" % anim_name)
		return
	current = anim_name
	index = 0
	_time = 0.0
	done = false
	_apply()


func update(delta: float) -> void:
	if current == "" or done:
		return
	var a: Dictionary = table[current]
	_time += delta * speed_scale
	var step := 1.0 / float(a["fps"])
	while _time >= step:
		_time -= step
		index += 1
		if index >= int(a["frames"]):
			if a.get("loop", true):
				index = 0
			else:
				index = int(a["frames"]) - 1
				done = true
				_apply()
				finished.emit(current)
				return
	_apply()


## 진행 정도 0..1 (반복하지 않는 동작의 타이밍 맞출 때)
func progress() -> float:
	if current == "":
		return 0.0
	var a: Dictionary = table[current]
	return clampf((index + _time * float(a["fps"])) / float(a["frames"]), 0.0, 1.0)


func set_frame_index(i: int) -> void:
	index = i
	_time = 0.0
	_apply()


func _apply() -> void:
	var a: Dictionary = table[current]
	sprite.frame = int(a["row"]) * sprite.hframes + int(a.get("start", 0)) + index
