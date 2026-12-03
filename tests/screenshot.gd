extends Node
## 화면 확인용: 스테이지를 띄우고 정한 프레임에 화면을 PNG로 남긴다. (그래픽 드라이버가 있어야 함)
## 실행: godot --path . res://tests/screenshot.tscn -- out=폴더 shots=60,120 hold=D@30-200,SPACE@80-95 stage=0 at=70,19 boom=90
##   hold 는 "키@시작-끝" 목록 (물리 프레임 기준), at 은 시작 칸, boom 은 큰 소리를 낼 프레임

const STAGE_SCENE := "res://scenes/stage/stage.tscn"

var _out := "user://shots"
var _shots: Array[int] = [60]
var _holds: Array[Dictionary] = []
var _frame := 0
var _at := Vector2i(-1, -1)
var _boom := -1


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
				_shots.sort()
			"hold":
				for item in kv[1].split(","):
					var parts := item.split("@")
					var span := parts[1].split("-")
					_holds.append({"key": OS.find_keycode_from_string(parts[0]), "from": int(span[0]), "to": int(span[1])})
			"stage":
				Game.stage_index = int(kv[1])
			"at":
				var xy := kv[1].split(",")
				_at = Vector2i(int(xy[0]), int(xy[1]))
			"boom":
				_boom = int(kv[1])
	DirAccess.make_dir_recursive_absolute(_out)
	add_child(load(STAGE_SCENE).instantiate())


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2 and _at.x >= 0 and Stage.current:
		for p in Stage.current.players:
			p.global_position = Stage.current.map.cell_feet(_at)
		Stage.current.camera.snap_to_target()
	if _frame == _boom and SoundVision.current:
		SoundVision.current.big_sound(1.0, 2.5)
	for h in _holds:
		if _frame == h["from"]:
			_key(h["key"], true)
		elif _frame == h["to"]:
			_key(h["key"], false)


func _process(_delta: float) -> void:
	# 물리 프레임이 한 번에 여러 개 지나가도 놓치지 않게, 지난 것은 바로 찍는다
	if _shots.is_empty() or _shots[0] > _frame:
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/shot_%04d.png" % [_out, _shots[0]])
	_shots.remove_at(0)
	if _shots.is_empty():
		Sfx.quit_game()


func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)
