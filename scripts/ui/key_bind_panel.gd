class_name KeyBindPanel
extends Control
## 키 바꾸기: 키보드 1P, 키보드 2P, 패드 배치를 동작마다 다시 정한다.
## 줄을 고르고 누르면 "누르세요"가 깜빡이고, 다음에 누른 키(패드 버튼)가 그 동작이 된다.
## 같은 배치에서 이미 쓰던 키면 두 동작이 키를 맞바꾼다. 1P 와 2P 키보드 키는 겹칠 수 없다.

signal closed

const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const COL_HEAD := Color("7d7d8c")
const COL_NOTE := Color(Color("7d7d8c"), 0.6)   ## 회색을 옅게 (팔레트 안에서)
const COL_WARN := Color("f0a830")
const MESSAGE_TIME := 2.2

var layout := "kb1"
var list: MenuList

var _waiting := ""          ## 입력을 기다리는 동작 ("" 이면 안 기다림)
var _message := ""
var _message_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	list = MenuList.new()
	list.centered = false
	list.top = 32.0
	list.row_h = 13
	list.label_x = 84.0
	list.value_x = 240.0
	add_child(list)
	list.chosen.connect(_on_chosen)
	list.adjusted.connect(_on_adjusted)
	list.paged.connect(_switch_layout)
	list.cancelled.connect(_close)


func open() -> void:
	visible = true
	_waiting = ""
	list.waiting_row = -1
	_message = ""
	_rebuild(false)
	list.activate()


func _rebuild(keep := true) -> void:
	var rows: Array[Dictionary] = [
		{"id": "layout", "text": "배치", "kind": "choice", "value": Controls.LAYOUT_NAMES[layout],
			"note": "좌우로 바꾼다  (Q·E / LB·RB)"},
	]
	for action in Controls.ACTIONS:
		rows.append({"id": action, "text": Controls.ACTION_NAMES[action], "kind": "button",
			"value": Controls.binding_text(layout, action)})
	rows.append({"id": "reset", "text": "기본값으로", "kind": "button", "note": "이 배치를 처음대로 되돌린다"})
	rows.append({"id": "back", "text": "돌아가기", "kind": "button"})
	list.set_items(rows, keep)


func _process(delta: float) -> void:
	if _message_t > 0.0:
		_message_t -= delta
		if _message_t <= 0.0:
			_message = ""
	queue_redraw()


func _on_chosen(id: String) -> void:
	match id:
		"reset":
			Controls.reset_layout(layout)
			Sfx.play("sheath", -8.0)
			_rebuild()
		"back":
			_close()
		_:
			_waiting = id
			list.waiting_row = list.index
			Sfx.play("staff_tap", -10.0, 1.2)


func _on_adjusted(id: String, step: int) -> void:
	if id == "layout":
		_switch_layout(step)


func _switch_layout(step: int) -> void:
	if _waiting != "":
		return
	var i := Controls.LAYOUTS.find(layout)
	layout = Controls.LAYOUTS[wrapi(i + step, 0, Controls.LAYOUTS.size())]
	Sfx.play("drip", -14.0, 1.0)
	_rebuild()


func _close() -> void:
	if _waiting != "":
		return
	visible = false
	list.active = false
	closed.emit()


# ---------------------------------------------------------------- 새 키 받기

func _input(event: InputEvent) -> void:
	if _waiting == "" or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		get_viewport().set_input_as_handled()
		if key == KEY_ESCAPE:
			_stop_waiting()
			return
		if layout == "pad":
			return
		if Controls.RESERVED_KEYS.has(key):
			_say("그 키는 쓸 수 없다 (멈춤·2P 참여·전체 화면)")
			return
		if Controls.key_taken_by_other(layout, key):
			_say("%s 쪽에서 쓰는 키다" % ("2P" if layout == "kb1" else "1P"))
			return
		_bind({"key": key})
	elif event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		var button := (event as InputEventJoypadButton).button_index
		if button == JOY_BUTTON_START:
			_stop_waiting()
			return
		if layout != "pad":
			return
		_bind({"button": button})
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_stop_waiting()
	elif event is InputEventJoypadMotion and layout == "pad":
		var axis := (event as InputEventJoypadMotion).axis
		# 트리거만 받는다 (스틱은 늘 움직이기에 쓴다)
		if (axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT) and event.axis_value > 0.6:
			get_viewport().set_input_as_handled()
			_bind({"axis": axis, "dir": 1})


func _bind(b: Dictionary) -> void:
	Controls.set_binding(layout, _waiting, b)
	Sfx.play("staff_tap", -6.0)
	_stop_waiting()
	_rebuild()


func _stop_waiting() -> void:
	_waiting = ""
	list.waiting_row = -1
	# 방금 누른 키가 메뉴 조작으로 다시 읽히지 않게
	list.input.reset()


func _say(text: String) -> void:
	_message = text
	_message_t = MESSAGE_TIME
	Sfx.play("clang_block", -16.0, 0.8)


# ---------------------------------------------------------------- 그리기

func _draw() -> void:
	var ascent := FONT.get_ascent(FONT_SIZE)
	var w := size.x
	_center("키 바꾸기", 10.0 + ascent, COL_HEAD)
	draw_rect(Rect2(floorf(w * 0.5 - 40.0), 25, 80, 1), MenuList.COL_DISABLED)
	var note := ""
	var col := COL_NOTE
	if _message != "":
		note = _message
		col = COL_WARN
	elif _waiting != "":
		note = "Esc 나 패드 Menu 로 그만둔다"
	else:
		note = str(list.current_item().get("note", ""))
	if note != "":
		_center(note, 166.0 + ascent, col)


func _center(text: String, baseline: float, col: Color) -> void:
	var tw := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(FONT, Vector2(floorf((size.x - tw) * 0.5), baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
