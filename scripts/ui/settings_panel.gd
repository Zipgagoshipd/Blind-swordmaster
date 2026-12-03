class_name SettingsPanel
extends Control
## 설정: 소리 크기, 화면 흔들림, 잔상 길게, 전체 화면, 키 바꾸기.
## 처음 화면과 일시정지 메뉴가 같이 쓴다. 바꾸는 즉시 반영되고 닫을 때 저장한다.

signal closed

const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const COL_HEAD := Color("7d7d8c")
const COL_NOTE := Color(Color("7d7d8c"), 0.6)   ## 회색을 옅게 (팔레트 안에서)
const VOLUME_STEP := 0.1

var list: MenuList
var keys: KeyBindPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	list = MenuList.new()
	list.centered = false
	list.top = 44.0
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
		{"id": "shake", "text": "화면 흔들림", "kind": "toggle", "value": Settings.screen_shake,
			"note": "칼이 부딪히고 큰 소리가 날 때"},
		{"id": "afterimage", "text": "잔상 길게", "kind": "toggle", "value": Settings.long_afterimage,
			"note": "소리가 지나간 윤곽과 잔상이 오래 남는다"},
		{"id": "fullscreen", "text": "전체 화면", "kind": "toggle", "value": Settings.fullscreen,
			"note": "F11 로도 바꿀 수 있다"},
		{"id": "keys", "text": "키 바꾸기", "kind": "button", "note": "키보드 1P·2P, 패드"},
		{"id": "back", "text": "돌아가기", "kind": "button"},
	]
	list.set_items(rows)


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


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if keys.visible:
		return
	var ascent := FONT.get_ascent(FONT_SIZE)
	_center("설정", 18.0 + ascent, COL_HEAD)
	draw_rect(Rect2(floorf(size.x * 0.5 - 40.0), 34, 80, 1), MenuList.COL_DISABLED)
	var note := str(list.current_item().get("note", ""))
	if note != "":
		_center(note, 160.0 + ascent, COL_NOTE)


func _center(text: String, baseline: float, col: Color) -> void:
	var tw := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(FONT, Vector2(floorf((size.x - tw) * 0.5), baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
