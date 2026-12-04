extends Node
## 헤드리스 이야기 점검: 처음 켜면 처음 이야기 → 끝나면 처음 화면 → 다음부터는 곧바로 처음 화면 →
## 설정의 스토리 다시 보기 → Esc 길게 눌러 건너뛰기 → 정수를 마시면 끝 이야기 → 끝 화면 →
## 끝 이야기를 본 뒤에는 설정에 끝 이야기 다시 보기가 생긴다.
## 실행: godot --headless --path . res://tests/story_test.tscn
## 마지막 줄에 "STORY OK" 가 찍히면 통과. 점검이 만든 파일은 끝에 지운다.

const TITLE := "res://scenes/ui/title.tscn"
const USER_FILES: Array[String] = ["user://save.json", "user://settings.json", "user://achievements.json"]
const FAST := 8.0             ## 이야기를 이만큼 빨리 돌린다

var _failed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	_clean_files()
	SteamManager.unlocked.clear()
	Settings.story_seen = false
	Settings.ending_seen = false
	StoryPlayer.auto_advance = 0.05
	get_tree().current_scene = null
	get_tree().change_scene_to_file(TITLE)
	await _first_launch()
	await _second_launch()
	await _replay_and_skip()
	await _ending()
	await _ending_row()
	_clean_files()
	if not _failed:
		print("STORY OK")
		Sfx.quit_game(0)


func _first_launch() -> void:
	var story: Node = await _wait_scene("Story")
	_check(story != null and story.part == "prologue", "처음 켰는데 처음 이야기가 아님")
	Engine.time_scale = FAST
	var title: Node = await _wait_scene("Title", 4000)
	Engine.time_scale = 1.0
	_check(title != null and title.mode == 0, "처음 이야기가 끝나고 처음 화면으로 오지 않음")
	_check(Settings.story_seen, "처음 이야기를 본 것이 기록되지 않음")
	_check(FileAccess.file_exists("user://settings.json"), "이야기를 본 뒤 설정이 저장되지 않음")
	print("처음 이야기: 됨")


func _second_launch() -> void:
	get_tree().change_scene_to_file(TITLE)
	await _frames(10)
	var title: Node = await _wait_scene("Title")
	await _frames(20)
	_check(get_tree().current_scene == title, "두 번째로 켰는데 이야기가 또 나옴")
	print("두 번째부터 곧바로 처음 화면: 됨")


func _replay_and_skip() -> void:
	var title: Node = get_tree().current_scene
	await _tap(KEY_X)
	await _frames(80)
	_check(title.mode == 2, "메뉴가 나오지 않음")
	title.menu.select("settings")
	await _tap(KEY_ENTER)
	var panel: SettingsPanel = title.settings
	_check(panel.visible, "설정이 열리지 않음")
	var ids: Array[String] = []
	for it in panel.list.items:
		ids.append(it["id"])
	_check(ids.has("prologue"), "설정에 스토리 다시 보기가 없음")
	_check(not ids.has("epilogue"), "끝 이야기를 보지 않았는데 끝 이야기 다시 보기가 있음")
	panel.list.select("prologue")
	await _tap(KEY_ENTER)
	var story: Node = await _wait_scene("Story")
	_check(story != null and Game.story_replay, "스토리 다시 보기가 열리지 않음")
	await _frames(60)
	# 건너뛰면 남은 장면이 한꺼번에 지나가 곧바로 처음 화면으로 바뀐다
	_key(KEY_ESCAPE, true)
	var skipped := false
	for i in 120:
		await _frames(1)
		if not is_instance_valid(story) or story.skipping:
			skipped = true
			break
	_key(KEY_ESCAPE, false)
	_check(skipped, "Esc 를 길게 눌러도 건너뛰지 않음")
	var back: Node = await _wait_scene("Title", 600)
	_check(back != null, "건너뛴 뒤 처음 화면으로 돌아오지 않음")
	print("스토리 다시 보기와 건너뛰기: 됨")


func _ending() -> void:
	Game.drink_essence()
	var story: Node = await _wait_scene("Story")
	_check(story != null and story.part == "epilogue", "정수를 마셨는데 끝 이야기가 아님")
	_check(SteamManager.is_unlocked("ESSENCE"), "정수 업적이 기록되지 않음")
	Engine.time_scale = FAST
	var ending: Node = await _wait_scene("Ending", 4000)
	Engine.time_scale = 1.0
	_check(ending != null, "끝 이야기 뒤에 끝 화면이 나오지 않음")
	_check(Settings.ending_seen, "끝 이야기를 본 것이 기록되지 않음")
	print("끝 이야기: 됨")


func _ending_row() -> void:
	Game.to_title()
	var title: Node = await _wait_scene("Title")
	await _tap(KEY_X)
	await _frames(80)
	title.menu.select("settings")
	await _tap(KEY_ENTER)
	var ids: Array[String] = []
	for it in title.settings.list.items:
		ids.append(it["id"])
	_check(ids.has("epilogue"), "끝 이야기를 본 뒤에도 끝 이야기 다시 보기가 없음")
	print("끝 이야기 다시 보기 줄: 됨")


# ---------------------------------------------------------------- 도우미

func _wait_scene(scene_name: String, limit := 300) -> Node:
	for i in limit:
		await _frames(1)
		var s := get_tree().current_scene
		if s != null and s.name == scene_name and s.is_node_ready():
			await _frames(5)
			return s
	_check(false, "%s 장면이 열리지 않음" % scene_name)
	return null


func _clean_files() -> void:
	for path in USER_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _tap(keycode: Key) -> void:
	_key(keycode, true)
	await _frames(4)
	_key(keycode, false)
	await _frames(4)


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
	push_error("STORY FAIL: " + msg)
	Engine.time_scale = 1.0
	Sfx.quit_game(1)
