extends Node
## 헤드리스 메뉴 점검: 처음 화면 → 설정과 키 바꾸기 → 새로하기 → 장승에서 저장 → 요괴를 쓰러뜨리면 저장 →
## 일시정지 → 처음 화면으로 → 이어하기로 장승 앞에서 다시 시작 (쓰러뜨린 요괴는 다시 서지 않음) → 업적 기록.
## 실행: godot --headless --path . res://tests/menu_test.tscn
## 마지막 줄에 "MENU OK" 가 찍히면 통과. 점검이 만든 저장 파일은 끝에 지운다.

const TITLE := "res://scenes/ui/title.tscn"
const USER_FILES: Array[String] = ["user://save.json", "user://settings.json", "user://achievements.json"]

var _failed := false
var _gone: Array[int] = []     ## 첫 판에서 쓰러뜨린 요괴 번호
var _left := 0                 ## 그 뒤 남은 요괴 수


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	_clean_files()
	for layout in Controls.LAYOUTS:
		Controls.reset_layout(layout)
	SteamManager.unlocked.clear()
	Settings.story_seen = true
	get_tree().current_scene = null
	get_tree().change_scene_to_file(TITLE)
	var title: Node = await _wait_scene("Title")
	await _title_menu(title)
	await _mouse(title)
	await _settings(title)
	await _key_rebinding(title)
	await _new_game(title)
	await _checkpoint_save()
	await _kill_save()
	await _pause()
	await _continue()
	_achievement()
	_clean_files()
	if not _failed:
		print("MENU OK")
		Sfx.quit_game(0)


# ---------------------------------------------------------------- 장면들

func _title_menu(title: Node) -> void:
	_check(title.mode == 0, "처음 화면이 기다림 상태가 아님")
	await _tap(KEY_X)
	await _frames(80)
	_check(title.mode == 2, "두드린 뒤 메뉴가 나오지 않음 (상태 %d)" % title.mode)
	var menu: MenuList = title.menu
	_check(not menu.items[0]["enabled"], "저장이 없는데 이어하기를 고를 수 있음")
	_check(menu.current_id() == "new", "처음 고른 줄이 새로하기가 아님")
	await _tap(KEY_UP)
	_check(menu.current_id() == "quit", "꺼진 이어하기를 건너뛰지 않음 (%s)" % menu.current_id())
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	_check(menu.current_id() == "settings", "아래로 내려가지 않음")
	print("처음 화면과 메뉴: 됨")


## 마우스: 가리키면 고르고, 누르면 열고, 칸을 누르면 소리 크기, 오른쪽 단추로 닫는다
func _mouse(title: Node) -> void:
	var menu: MenuList = title.menu
	var row_y := func(list: MenuList, i: int) -> float: return list.top + i * list.row_h + list.row_h * 0.5
	await _mouse_move(Vector2(160, row_y.call(menu, 3)))
	_check(menu.current_id() == "quit", "가리킨 줄이 골라지지 않음 (%s)" % menu.current_id())
	await _mouse_move(Vector2(20, row_y.call(menu, 2)))
	_check(menu.current_id() == "quit", "글자 밖을 가리켰는데 골라짐")
	await _mouse_click(Vector2(160, row_y.call(menu, 2)))
	var panel: SettingsPanel = title.settings
	_check(panel.visible and title.mode == 3, "눌러도 설정이 열리지 않음")
	var volume := Settings.master_volume
	var x0 := panel.list.value_x - MenuList.SLIDER_CELLS * 4 + 1
	await _mouse_click(Vector2(x0 + 2 * 4 + 1, row_y.call(panel.list, 0)))
	_check(is_equal_approx(Settings.master_volume, 0.3), "셋째 칸을 눌렀는데 소리가 0.3 이 아님 (%.2f)" % Settings.master_volume)
	await _mouse_click(Vector2(x0 + (roundi(volume * 10.0) - 1) * 4 + 1, row_y.call(panel.list, 0)))
	_check(is_equal_approx(Settings.master_volume, volume), "소리 크기가 되돌아가지 않음")
	await _mouse_click(Vector2(160, 90), MOUSE_BUTTON_RIGHT)
	_check(not panel.visible and title.mode == 2 and menu.current_id() == "settings", "오른쪽 단추로 설정이 닫히지 않음")
	print("마우스: 됨")


func _settings(title: Node) -> void:
	await _tap(KEY_ENTER)
	var panel: SettingsPanel = title.settings
	_check(panel.visible, "설정이 열리지 않음")
	var volume := Settings.master_volume
	await _tap(KEY_LEFT)
	_check(is_equal_approx(Settings.master_volume, volume - 0.1), "전체 소리가 줄지 않음")
	await _tap(KEY_RIGHT)
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	_check(panel.list.current_id() == "shake", "화면 흔들림 줄로 가지 않음")
	var shake := Settings.screen_shake
	await _tap(KEY_ENTER)
	_check(Settings.screen_shake != shake, "화면 흔들림이 바뀌지 않음")
	await _tap(KEY_RIGHT)
	_check(Settings.screen_shake == shake, "화면 흔들림이 되돌아가지 않음")
	await _tap(KEY_DOWN)
	var long_before := Settings.long_afterimage
	await _tap(KEY_ENTER)
	_check(Settings.long_afterimage != long_before, "잔상 길게가 바뀌지 않음")
	await _tap(KEY_ENTER)
	print("설정: 됨")


func _key_rebinding(title: Node) -> void:
	var panel: SettingsPanel = title.settings
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	_check(panel.list.current_id() == "keys", "키 바꾸기 줄로 가지 않음")
	await _tap(KEY_ENTER)
	var keys: KeyBindPanel = panel.keys
	_check(keys.visible, "키 바꾸기가 열리지 않음")
	for i in 6:
		await _tap(KEY_DOWN)
	_check(keys.list.current_id() == "attack", "공격 줄로 가지 않음 (%s)" % keys.list.current_id())
	await _tap(KEY_ENTER)
	_check(keys.list.waiting_row >= 0, "새 키를 기다리지 않음")
	await _tap(KEY_U)
	_check(_first_key("kb1", "attack") == KEY_U, "공격이 U 로 바뀌지 않음")
	# 이미 쓰는 키를 고르면 맞바꾼다
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	await _tap(KEY_U)
	_check(_first_key("kb1", "block") == KEY_U and _first_key("kb1", "attack") == KEY_K, "막기와 공격이 맞바뀌지 않음")
	# 2P 키보드 키는 1P 가 가져갈 수 없다
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	await _tap(KEY_KP_1)
	_check(_first_key("kb1", "sound") == KEY_L and keys.list.waiting_row >= 0, "2P 키를 1P 에 묶어 버림")
	await _tap(KEY_ESCAPE)
	_check(keys.list.waiting_row < 0, "Esc 로 기다림이 풀리지 않음")
	# 패드 배치로 넘겨 보기
	await _tap(KEY_E)
	await _tap(KEY_E)
	_check(keys.layout == "pad", "패드 배치로 넘어가지 않음 (%s)" % keys.layout)
	await _tap(KEY_Q)
	await _tap(KEY_Q)
	_check(keys.layout == "kb1", "키보드 1P 로 돌아오지 않음")
	# 기본값으로
	await _tap(KEY_DOWN)
	_check(keys.list.current_id() == "interact", "상호작용 줄로 가지 않음 (%s)" % keys.list.current_id())
	await _tap(KEY_DOWN)
	_check(keys.list.current_id() == "reset", "기본값 줄로 가지 않음 (%s)" % keys.list.current_id())
	await _tap(KEY_ENTER)
	_check(_first_key("kb1", "attack") == KEY_J and _first_key("kb1", "block") == KEY_K, "기본값으로 돌아가지 않음")
	await _tap(KEY_ESCAPE)
	_check(not keys.visible and panel.list.visible, "키 바꾸기에서 설정으로 돌아가지 않음")
	await _tap(KEY_ESCAPE)
	_check(not panel.visible and title.mode == 2, "설정에서 메뉴로 돌아가지 않음")
	_check(FileAccess.file_exists("user://settings.json"), "설정이 저장되지 않음")
	print("키 바꾸기: 됨")


func _new_game(title: Node) -> void:
	await _tap(KEY_UP)
	_check(title.menu.current_id() == "new", "새로하기 줄로 가지 않음")
	await _tap(KEY_ENTER)
	_check(title.mode == 5, "새로하기를 골랐는데 넘어가지 않음")
	await _wait_stage(0)
	var data := Game.read_save()
	_check(int(data.get("stage", -1)) == 0 and int(data.get("checkpoint", 0)) == -1, "새 판이 저장되지 않음")
	print("새로하기: 됨")


func _checkpoint_save() -> void:
	var stage := Game.stage
	var cp := stage.checkpoints[0]
	stage.players[0].teleport_to(cp.global_position)
	await _frames(20)
	_check(cp.active, "장승이 깨어나지 않음")
	_check(int(Game.read_save().get("checkpoint", -1)) == 0, "장승에서 저장되지 않음")
	print("장승 저장: 됨")


## 요괴를 쓰러뜨리면 곧바로 저장된다
func _kill_save() -> void:
	var stage := Game.stage
	var before := stage.remaining_enemies()
	for id in stage._alive.keys():
		if _gone.size() < 2:
			_gone.append(id)
	for id in _gone:
		(stage._alive[id] as Enemy).die(stage.players[0], true)
	await _frames(5)
	_left = stage.remaining_enemies()
	_check(_left == before - 2, "요괴를 쓰러뜨렸는데 남은 수가 줄지 않음 (%d → %d)" % [before, _left])
	var saved := _saved_kills()
	_check(saved.has(_gone[0]) and saved.has(_gone[1]), "쓰러뜨린 요괴가 저장되지 않음 (%s)" % str(saved))
	print("쓰러뜨린 요괴 저장: 됨")


func _pause() -> void:
	var stage := Game.stage
	await _tap(KEY_ESCAPE)
	_check(get_tree().paused and stage.pause_menu.visible, "Esc 로 멈추지 않음")
	_check(not stage.hud.visible, "멈춘 동안 HUD 가 보임")
	var x := stage.players[0].global_position.x
	_key(KEY_D, true)
	await _frames(20)
	_key(KEY_D, false)
	_check(is_equal_approx(stage.players[0].global_position.x, x), "멈춘 동안 주인공이 움직임")
	await _tap(KEY_ESCAPE)
	_check(not get_tree().paused and not stage.pause_menu.visible, "Esc 로 다시 풀리지 않음")
	# 창이 포커스를 잃으면 저절로 멈춘다
	stage.pause_menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(get_tree().paused, "포커스를 잃어도 멈추지 않음")
	await _tap(KEY_ENTER)
	_check(not get_tree().paused, "계속하기가 되지 않음")
	print("일시정지: 됨")
	# 처음 화면으로
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	_check(stage.pause_menu.list.current_id() == "title", "처음 화면으로 줄로 가지 않음")
	await _tap(KEY_ENTER)


func _continue() -> void:
	var title: Node = await _wait_scene("Title")
	_check(not get_tree().paused, "처음 화면인데 멈춰 있음")
	await _tap(KEY_SPACE)
	await _frames(80)
	_check(title.menu.items[0]["enabled"] and title.menu.current_id() == "continue", "이어하기가 켜지지 않음")
	await _tap(KEY_ENTER)
	await _wait_stage(0)
	var stage := Game.stage
	_check(Game.resume_checkpoint == 0 and stage.checkpoints[0].active, "저장된 장승이 켜져 있지 않음")
	var d := stage.players[0].global_position.distance_to(stage.checkpoints[0].global_position)
	_check(d < 32.0, "장승 앞에서 시작하지 않음 (거리 %.0f)" % d)
	_check(stage.remaining_enemies() == _left, "이어했더니 남은 요괴 수가 다름 (%d / %d)" % [stage.remaining_enemies(), _left])
	for id in _gone:
		_check(stage.killed.has(id) and not stage._alive.has(id), "쓰러뜨린 요괴가 다시 섬 (%d번)" % id)
	print("이어하기: 됨")


func _achievement() -> void:
	SteamManager.unlock("FIRST_PARRY")
	_check(SteamManager.is_unlocked("FIRST_PARRY"), "업적이 기록되지 않음")
	_check(FileAccess.file_exists(SteamManager.LOCAL_PATH), "업적 파일이 없음")
	print("업적 기록 (스팀 없이): 됨")


# ---------------------------------------------------------------- 도우미

func _wait_scene(scene_name: String) -> Node:
	for i in 300:
		await _frames(1)
		var s := get_tree().current_scene
		if s != null and s.name == scene_name and s.is_node_ready():
			await _frames(5)
			return s
	_check(false, "%s 장면이 열리지 않음" % scene_name)
	return null


func _wait_stage(index: int) -> void:
	for i in 600:
		await _frames(1)
		if Game.stage != null and is_instance_valid(Game.stage) and Game.stage.is_node_ready() \
				and Game.stage_index == index and Game.stage.map != null:
			break
	_check(Game.stage != null and Game.stage_index == index, "%d번째 마당이 열리지 않음" % (index + 1))
	await _frames(30)


## 저장 파일의 쓰러뜨린 요괴 번호 (JSON 은 수를 실수로 읽는다)
func _saved_kills() -> Array[int]:
	var out: Array[int] = []
	for v in Game.read_save().get("killed", []):
		out.append(int(v))
	return out


func _first_key(layout: String, action: String) -> int:
	var list: Array = Controls.bindings[layout][action]
	return int(list[0].get("key", -1)) if not list.is_empty() else -1


func _clean_files() -> void:
	for path in USER_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## 눌렀다 뗀다 (메뉴는 화면 프레임마다 읽으니 몇 프레임씩 둔다)
func _tap(keycode: Key) -> void:
	_key(keycode, true)
	await _frames(4)
	_key(keycode, false)
	await _frames(4)


func _mouse_move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	get_tree().root.push_input(ev, true)
	await _frames(2)


func _mouse_click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await _mouse_move(at)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = at
		ev.button_index = button
		ev.pressed = pressed
		get_tree().root.push_input(ev, true)
		await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _check(ok: bool, msg: String) -> void:
	if ok or _failed:
		return
	_failed = true
	push_error("MENU FAIL: " + msg)
	Sfx.quit_game(1)
