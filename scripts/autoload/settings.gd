extends Node
## 설정값을 user://settings.json 에 저장하고 불러온다.
## 스팀 클라우드가 user:// 폴더를 그대로 동기화할 수 있게 JSON 한 파일로 둔다.

signal changed

const PATH := "user://settings.json"
const WINDOW_SIZE := Vector2i(1280, 720)

var master_volume := 0.8      # 0..1
var sfx_volume := 0.9         # 0..1
var screen_shake := true
var long_afterimage := false  # 쉬운 모드: 잔상을 길게
var fullscreen := false
var bindings := {}            # 키 재설정 결과. 비어 있으면 기본 배치.
var story_seen := false       # 처음 이야기를 보았나 (보았으면 다음부터 곧바로 처음 화면)
var ending_seen := false      # 끝 이야기를 보았나 (설정에서 다시 볼 수 있다)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply()


## F11: 전체 화면 켜고 끄기 (어디서든)
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_F11:
		set_fullscreen(not fullscreen)
		save_settings()
		get_viewport().set_input_as_handled()


func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		# 스팀 덱에서 처음 켜면 전체 화면으로
		fullscreen = OS.get_environment("SteamDeck") == "1"
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	master_volume = clampf(float(data.get("master_volume", master_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx_volume", sfx_volume)), 0.0, 1.0)
	screen_shake = bool(data.get("screen_shake", screen_shake))
	long_afterimage = bool(data.get("long_afterimage", long_afterimage))
	fullscreen = bool(data.get("fullscreen", fullscreen))
	story_seen = bool(data.get("story_seen", story_seen))
	ending_seen = bool(data.get("ending_seen", ending_seen))
	var b = data.get("bindings", {})
	if typeof(b) == TYPE_DICTIONARY:
		bindings = b


func save_settings() -> void:
	var data := {
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"screen_shake": screen_shake,
		"long_afterimage": long_afterimage,
		"fullscreen": fullscreen,
		"story_seen": story_seen,
		"ending_seen": ending_seen,
		"bindings": bindings,
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


## 볼륨과 화면 모드를 실제로 반영한다.
func apply() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("UI", sfx_volume)
	_apply_window()
	changed.emit()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_window()
	changed.emit()


## 잔상과 윤곽이 남는 시간 배율 (쉬운 모드면 길게)
func afterimage_scale() -> float:
	return 2.0 if long_afterimage else 1.0


func _set_bus_volume(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))


func _apply_window() -> void:
	# 휴대폰은 늘 꽉 찬 화면이다 (창으로 돌리면 몰입 모드가 풀린다)
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	var mode := DisplayServer.window_get_mode()
	if fullscreen:
		if mode != DisplayServer.WINDOW_MODE_FULLSCREEN and mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(WINDOW_SIZE)
		var screen := DisplayServer.window_get_current_screen()
		var area := DisplayServer.screen_get_usable_rect(screen)
		DisplayServer.window_set_position(area.position + (area.size - WINDOW_SIZE) / 2)
