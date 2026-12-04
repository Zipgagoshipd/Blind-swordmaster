class_name SettingsPanel
extends Control
## 설정: 소리 크기, 화면 흔들림, 잔상 길게, 전체 화면, 키 바꾸기.
## 처음 화면과 일시정지 메뉴가 같이 쓴다. 바꾸는 즉시 반영되고 닫을 때 저장한다.
## 처음 화면에서 열면 이야기 다시 보기 줄이 붙는다 (끝 이야기는 한 번 본 뒤부터).

signal closed
signal story_requested(part: String)

const VOLUME_STEP := 0.1

var list: MenuList
var keys: KeyBindPanel
var from_title := false   ## 처음 화면에서 열었나


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	list = MenuList.new()
	list.centered = false
	list.row_h = 15
	list.label_x = 92.0
	list.value_x = 228.0
	add_child(list)
	list.chosen.connect(_on_chosen)
	list.adjusted.connect(_on_adjusted)
	list.cancelled.connect(_close)
	keys = KeyBindPanel.new()
	keys.visible = false
	add_child(keys)
	keys.closed.connect(_on_keys_closed)
	Settings.changed.connect(_refresh)


func open() -> void:
	visible = true
	keys.visible = false
	list.visible = true
	_refresh()
	list.index = 0
	list.activate()


func _refresh() -> void:
	var rows: Array[Dictionary] = [
		{"id": "master", "text": "전체 소리", "kind": "slider", "value": Settings.master_volume},
		{"id": "sfx", "text": "효과음", "kind": "slider", "value": Settings.sfx_volume},
		{"id": "shake", "text": "화면 흔들림", "kind": "toggle", "value": Settings.screen_shake},
		{"id": "afterimage", "text": "잔상 길게", "kind": "toggle", "value": Settings.long_afterimage},
	]
	# 휴대폰에는 창도 키보드도 없다
	if not OS.has_feature("mobile"):
		rows.append({"id": "fullscreen", "text": "전체 화면", "kind": "toggle", "value": Settings.fullscreen})
		rows.append({"id": "keys", "text": "키 바꾸기", "kind": "button"})
	if from_title:
		rows.append({"id": "prologue", "text": "스토리 다시 보기", "kind": "button"})
		if Settings.ending_seen:
			rows.append({"id": "epilogue", "text": "끝 이야기 다시 보기", "kind": "button"})
	rows.append({"id": "back", "text": "돌아가기", "kind": "button"})
	list.set_items(rows)
	list.top = floorf((get_viewport_rect().size.y - rows.size() * list.row_h) * 0.5)


func _on_adjusted(id: String, step: int) -> void:
	match id:
		"master":
			Settings.master_volume = clampf(snappedf(Settings.master_volume + step * VOLUME_STEP, VOLUME_STEP), 0.0, 1.0)
			Settings.apply()
			Sfx.play("staff_tap", -6.0)
		"sfx":
			Settings.sfx_volume = clampf(snappedf(Settings.sfx_volume + step * VOLUME_STEP, VOLUME_STEP), 0.0, 1.0)
			Settings.apply()
			Sfx.play("staff_tap", -6.0)
		"shake":
			Settings.screen_shake = not Settings.screen_shake
			Settings.apply()
			_tick()
		"afterimage":
			Settings.long_afterimage = not Settings.long_afterimage
			Settings.apply()
			_tick()
		"fullscreen":
			Settings.set_fullscreen(not Settings.fullscreen)
			_tick()


func _on_chosen(id: String) -> void:
	match id:
		"keys":
			list.visible = false
			list.active = false
			keys.open()
			Sfx.play("staff_tap", -10.0, 1.1)
		"prologue", "epilogue":
			Settings.save_settings()
			visible = false
			list.active = false
			story_requested.emit(id)
		"back":
			_close()


func _on_keys_closed() -> void:
	list.visible = true
	list.activate()
	Sfx.play("step_quiet", -6.0)


func _close() -> void:
	Settings.save_settings()
	visible = false
	list.active = false
	Sfx.play("step_quiet", -6.0)
	closed.emit()


func _tick() -> void:
	Sfx.play("drip", -12.0, 0.9)
