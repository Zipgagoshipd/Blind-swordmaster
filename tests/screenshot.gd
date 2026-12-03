extends Node
## 화면 확인용: 스테이지를 띄우고 정한 프레임에 화면을 PNG로 남긴다. (그래픽 드라이버가 있어야 함)
## 실행: godot --path . res://tests/screenshot.tscn -- out=폴더 shots=60,120 hold=D@30-200,SPACE@80-95 stage=0 p2=1
##   hold 는 "키@시작-끝" 목록 (물리 프레임 기준)

const STAGE_SCENE := "res://scenes/stage/stage.tscn"

var _out := "user://shots"
var _shots: Array[int] = [60]
var _holds: Array[Dictionary] = []
var _frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"out":
				_out = kv[1]
			"shots":
				_shots.clear()
				for n in kv[1].split(","):
					_shots.append(int(n))
			"hold":
				for item in kv[1].split(","):
					var parts := item.split("@")
					var span := parts[1].split("-")
					_holds.append({"key": OS.find_keycode_from_string(parts[0]), "from": int(span[0]), "to": int(span[1])})
			"stage":
				Game.stage_index = int(kv[1])
	DirAccess.make_dir_recursive_absolute(_out)
	add_child(load(STAGE_SCENE).instantiate())


func _physics_process(_delta: float) -> void:
	_frame += 1
	for h in _holds:
		if _frame == h["from"]:
			_key(h["key"], true)
		elif _frame == h["to"]:
			_key(h["key"], false)


func _process(_delta: float) -> void:
	if _shots.has(_frame):
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/shot_%04d.png" % [_out, _frame])
		_shots.erase(_frame)
		if _shots.is_empty():
			get_tree().quit()


func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)
