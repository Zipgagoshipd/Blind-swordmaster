extends Node
## 헤드리스 휴대폰 조작 점검: 화면 단추로 걷기·뛰기·베기, 여러 손가락 함께, 조용히 걷기 켜고 끄기,
## 아래 칸 + 뛰기로 발판 내려가기, 멈춤 단추, 휴대폰 뒤로 가기 (게임 중 멈춤 → 한 번 더면 다시 돌기),
## 화면으로 할 때는 키 이름을 숨기기, 키보드 S + Space 로 발판 내려가기.
## 실행: godot --headless --path . res://tests/touch_test.tscn
## 마지막 줄에 "TOUCH OK" 가 찍히면 통과.

const STAGE_SCENE := preload("res://scenes/stage/stage.tscn")
const LEDGE := Vector2i(33, 6)      ## 발판 위 칸 (tests/ledge.txt)

var stage: Stage
var p1: Swordsman
var touch: TouchControls
var _failed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.touch_seen = true      # 휴대폰에서 켠 것처럼
	Controls.touch_last = true
	var data := StageData.new()
	data.map_path = "res://tests/ledge.txt"
	data.theme = "bamboo"
	stage = STAGE_SCENE.instantiate()
	stage.data = data
	add_child(stage)
	_run()


func _run() -> void:
	await _frames(10)
	p1 = stage.players[0] as Swordsman
	touch = _find_touch(stage)
	_check(touch != null and touch.visible, "화면 단추가 보이지 않음")
	await _walk_and_jump()
	await _many_fingers()
	await _quiet_toggle()
	await _drop_through()
	await _pause_button()
	await _go_back()
	await _key_label()
	await _drop_keys()
	if not _failed:
		print("TOUCH OK")
		Sfx.quit_game(0)


# ---------------------------------------------------------------- 장면들

## 판 오른쪽을 누르고 있으면 걷고, 뛰기 단추로 뛴다
func _walk_and_jump() -> void:
	var stick := TouchControls.PAD_C
	var x := p1.global_position.x
	_touch(0, stick + Vector2(26.0, 0.0), true)
	await _frames(30)
	_check(p1.global_position.x > x + 20.0, "판을 눌러도 오른쪽으로 걷지 않음")
	# 손가락을 왼쪽으로 끌면 돌아선다
	_drag(0, stick + Vector2(-26.0, 0.0))
	await _frames(30)
	_check(p1.velocity.x < -1.0, "왼쪽으로 끌어도 돌아서지 않음")
	_touch(0, stick + Vector2(-26.0, 0.0), false)
	await _frames(20)
	_check(absf(p1.velocity.x) < 1.0, "손을 떼도 멈추지 않음")
	print("판으로 걷기: 됨")
	var y := p1.global_position.y
	_touch(1, _button("jump"), true)
	await _frames(3)
	_touch(1, _button("jump"), false)
	var top := y
	for i in 30:
		await _frames(1)
		top = minf(top, p1.global_position.y)
	_check(top < y - 24.0, "뛰기 단추로 뛰지 않음")
	await _frames(40)
	print("뛰기 단추: 됨")


## 걸으면서 베기: 손가락 둘을 따로 따라간다
func _many_fingers() -> void:
	var stick := TouchControls.PAD_C
	var x := p1.global_position.x
	_touch(0, stick + Vector2(26.0, 0.0), true)
	await _frames(6)
	_touch(1, _button("attack"), true)
	await _frames(3)
	_touch(1, _button("attack"), false)
	await _frames(2)
	_check(p1._slash > 0.0, "걷는 동안 공격 단추로 베지 않음")
	await _frames(30)
	_check(p1.global_position.x > x + 10.0, "베는 동안 판을 누른 손가락을 놓침")
	_touch(0, stick + Vector2(26.0, 0.0), false)
	await _frames(30)
	print("여러 손가락: 됨")


## 조용히 걷기 단추는 누를 때마다 켜고 끈다
func _quiet_toggle() -> void:
	var stick := TouchControls.PAD_C
	await _tap(2, _button("quiet"))
	_touch(0, stick + Vector2(26.0, 0.0), true)
	await _frames(20)
	_check(p1.is_sneaking(), "조용히 걷기를 켰는데 조용히 걷지 않음")
	await _tap(2, _button("quiet"))
	await _frames(20)
	_check(not p1.is_sneaking(), "조용히 걷기를 껐는데 그대로임")
	_touch(0, stick + Vector2(26.0, 0.0), false)
	await _frames(20)
	print("조용히 걷기 단추: 됨")


## 발판 위에서: 그냥 뛰면 위로, 조용히 걷는 중에 뛰어도 위로, 아래 칸을 누른 채 뛰면 아래로
func _drop_through() -> void:
	var y := await _stand_on_ledge()
	await _tap(1, _button("jump"))
	_check(await _top_after_jump() < y - 24.0, "발판 위에서 뛰기 단추로 뛰지 않음")
	await _frames(40)
	await _tap(2, _button("quiet"))
	await _tap(1, _button("jump"))
	_check(await _top_after_jump() < y - 24.0, "조용히 걷는 중에 뛰었더니 발판 아래로 떨어짐")
	await _frames(40)
	await _tap(2, _button("quiet"))
	_check(p1.is_on_floor() and absf(p1.global_position.y - y) < 2.0, "뛰고 나서 발판 위로 돌아오지 않음")
	var down := TouchControls.DOWN_BOX.get_center()
	_touch(0, down, true)
	await _frames(3)
	_check(Controls.slot(0).pressed("down") and is_zero_approx(Controls.slot(0).move), "아래 칸을 눌렀는데 아래가 아님")
	await _tap(1, _button("jump"))
	await _frames(40)
	_touch(0, down, false)
	_check(p1.global_position.y > y + 40.0 and p1.is_on_floor(), "아래 칸을 누른 채 뛰어도 발판 아래로 내려가지 않음")
	await _frames(10)
	print("아래 칸으로 발판 내려가기: 됨")


## 키보드: S 를 누른 채 Space 면 발판 아래로
func _drop_keys() -> void:
	var y := await _stand_on_ledge()
	_key(KEY_S, true)
	await _frames(2)
	_key(KEY_SPACE, true)
	await _frames(3)
	_key(KEY_SPACE, false)
	await _frames(40)
	_key(KEY_S, false)
	_check(p1.global_position.y > y + 40.0 and p1.is_on_floor(), "S 를 누른 채 Space 를 눌러도 발판 아래로 내려가지 않음")
	print("S + Space 로 발판 내려가기: 됨")


## 멈춤 단추: 멈추고, 멈춘 동안에는 화면 단추를 숨긴다
func _pause_button() -> void:
	await _tap(3, _button("pause"))
	await _frames(2)
	_check(get_tree().paused and stage.pause_menu.visible, "멈춤 단추로 멈추지 않음")
	_check(not touch.visible, "멈춘 동안 화면 단추가 보임")
	_check(Controls.touch_held.is_empty() or not Controls.touch_held.values().has(true), "멈춘 동안 누른 것이 남음")
	# 뒤로 가기로 다시 돈다
	Controls.go_back()
	await _frames(20)
	_check(not get_tree().paused and not stage.pause_menu.visible, "멈춘 동안 뒤로 가기로 풀리지 않음")
	await _frames(2)
	_check(touch.visible, "다시 돌았는데 화면 단추가 숨어 있음")
	print("멈춤 단추: 됨")


## 휴대폰 뒤로 가기: 게임 중이면 멈추고, 한 번 더면 다시 돈다 (꺼지지 않는다)
func _go_back() -> void:
	_check(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "뒤로 가기에 게임이 꺼지게 되어 있음")
	get_tree().root.go_back_requested.emit()
	await _frames(20)
	_check(get_tree().paused and stage.pause_menu.visible, "뒤로 가기로 멈추지 않음")
	get_tree().root.go_back_requested.emit()
	await _frames(20)
	_check(not get_tree().paused and not stage.pause_menu.visible, "뒤로 가기를 한 번 더 눌러도 풀리지 않음")
	print("뒤로 가기: 됨")


## 화면으로 할 때는 누를 키 이름을 보이지 않고, 키를 만지면 다시 보인다
func _key_label() -> void:
	_check(Controls.action_label(Controls.slot(0), "interact") == "", "화면으로 하는데 키 이름이 보임")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F2
	ev.keycode = KEY_F2
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await _frames(2)
	_check(Controls.action_label(Controls.slot(0), "interact") == "E", "키를 만졌는데 키 이름이 E 가 아님")
	print("키 이름 숨기기: 됨")


# ---------------------------------------------------------------- 도구

## 발판 위에 세우고 발 높이를 돌려준다
func _stand_on_ledge() -> float:
	p1.respawn_at(stage.map.cell_feet(LEDGE))
	stage.camera.snap_to_target()
	await _frames(20)
	_check(p1.is_on_floor() and p1.on_oneway, "발판 위에 서지 않음")
	return p1.global_position.y


## 뛰고 나서 가장 높이 오른 발 높이
func _top_after_jump() -> float:
	var top := p1.global_position.y
	for i in 30:
		await _frames(1)
		top = minf(top, p1.global_position.y)
	return top


func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _find_touch(n: Node) -> TouchControls:
	for c in n.get_children():
		if c is TouchControls:
			return c
		var found := _find_touch(c)
		if found:
			return found
	return null


func _button(b: String) -> Vector2:
	return TouchControls.BUTTONS[b]["at"]


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = at
	ev.pressed = pressed
	get_tree().root.push_input(ev, true)


func _drag(index: int, at: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = at
	get_tree().root.push_input(ev, true)


func _tap(index: int, at: Vector2) -> void:
	_touch(index, at, true)
	await _frames(3)
	_touch(index, at, false)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(ok: bool, msg: String) -> void:
	if ok or _failed:
		return
	_failed = true
	push_error("TOUCH FAIL: " + msg)
	Sfx.quit_game(1)
