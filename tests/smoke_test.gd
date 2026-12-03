extends Node
## 헤드리스 점검용: 스테이지를 띄우고 키 입력을 흉내 내며 몇 초 돌려 본다.
## 실행: godot --headless --path . res://tests/smoke_test.tscn
## 로그에 ERROR 가 없고 마지막 줄에 "SMOKE OK" 가 찍히면 통과.

const STAGE_SCENE := "res://scenes/stage/stage.tscn"

## [물리 프레임, 키, 누름 여부]
const TIMELINE := [
	[40, KEY_D, true],
	[90, KEY_SPACE, true],
	[100, KEY_SPACE, false],
	[120, KEY_L, true],
	[124, KEY_L, false],
	[160, KEY_SPACE, true],
	[200, KEY_SPACE, false],
	[260, KEY_SHIFT, true],
	[320, KEY_SHIFT, false],
	[330, KEY_D, false],
	[340, KEY_A, true],
	[380, KEY_A, false],
]
const END_FRAME := 420

var _frame := 0
var _start_x := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_compile_all("res://scripts")
	add_child(load(STAGE_SCENE).instantiate())


## 테스트에서 안 쓰이는 스크립트도 컴파일 오류가 없는지 전부 불러 본다.
func _compile_all(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		_fail("폴더를 못 엶: " + dir_path)
		return
	for sub in dir.get_directories():
		_compile_all(dir_path.path_join(sub))
	for file in dir.get_files():
		if file.ends_with(".gd"):
			var script: Script = load(dir_path.path_join(file))
			if script == null or not script.can_instantiate():
				_fail("스크립트 컴파일 실패: " + dir_path.path_join(file))


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 30:
		var p := _player()
		if p == null:
			_fail("플레이어가 생기지 않음")
			return
		_start_x = p.global_position.x
	if _frame == 140:
		_check_staff_wave()
	for step in TIMELINE:
		if step[0] == _frame:
			_send_key(step[1], step[2])
	if _frame == END_FRAME:
		var p := _player()
		if p == null:
			_fail("플레이어가 사라짐")
			return
		var moved := p.global_position.x - _start_x
		print("이동 거리: %.1f px, 위치 %s" % [moved, p.global_position])
		if moved < 100.0:
			_fail("오른쪽으로 충분히 움직이지 않음")
			return
		print("SMOKE OK")
		Sfx.quit_game(0)


## 지팡이 소리가 위쪽 일곱 칸까지 퍼져 그 칸이 밝아졌는지
func _check_staff_wave() -> void:
	var p := _player()
	var vision := SoundVision.current
	if p == null or vision == null:
		_fail("소리 시야가 없음")
		return
	var probe := p.global_position + Vector2(0, -7 * LevelMap.TILE - 6)
	var light := vision.light_at(probe)
	print("지팡이 음파 밝기: %.2f" % light)
	if light < 0.3:
		_fail("지팡이 소리가 퍼지지 않음")


func _player() -> Player:
	if Stage.current == null or Stage.current.players.is_empty():
		return null
	return Stage.current.players[0]


func _send_key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _fail(msg: String) -> void:
	push_error("SMOKE FAIL: " + msg)
	Sfx.quit_game(1)
