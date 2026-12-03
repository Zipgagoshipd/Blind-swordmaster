class_name KeyBindPanel
extends Control
## 키 바꾸기: 키보드 1P, 키보드 2P, 패드 배치를 동작마다 다시 정한다.
## 줄을 고르고 누르면 값 자리에 밑줄이 깜빡이고, 다음에 누른 키(패드 버튼)가 그 동작이 된다.
## 같은 배치에서 이미 쓰던 키면 두 동작이 키를 맞바꾼다. 1P 와 2P 키보드 키는 겹칠 수 없다.
## 쓸 수 없는 키를 누르면 둔한 쇳소리만 나고 계속 기다린다.

signal closed

var layout := "kb1"
var list: MenuList

var _waiting := ""          ## 입력을 기다리는 동작 ("" 이면 안 기다림)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	list = MenuList.new()
	list.centered = false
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
	_rebuild(false)
	list.activate()


func _rebuild(keep := true) -> void:
	var rows: Array[Dictionary] = [
		{"id": "layout", "text": "배치", "kind": "choice", "value": Controls.LAYOUT_NAMES[layout]},
	]
	for action in Controls.ACTIONS:
		rows.append({"id": action, "text": Controls.ACTION_NAMES[action], "kind": "button",
			"value": Controls.binding_text(layout, action)})
	rows.append({"id": "reset", "text": "기본값으로", "kind": "button"})
	rows.append({"id": "back", "text": "돌아가기", "kind": "button"})
	list.set_items(rows, keep)
	list.top = floorf((get_viewport_rect().size.y - rows.size() * list.row_h) * 0.5)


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
		# 멈춤·2P 참여·전체 화면 키, 다른 쪽 키보드가 쓰는 키는 받지 않는다
		if Controls.RESERVED_KEYS.has(key) or Controls.key_taken_by_other(layout, key):
			_refuse()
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


func _refuse() -> void:
	Sfx.play("clang_block", -16.0, 0.8)
