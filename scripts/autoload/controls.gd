extends Node
## 입력 장치를 플레이어에 배정하고 매 물리 프레임 상태를 읽는다.
## 키보드는 두 배치(kb1: A/D 쪽, kb2: 방향키+숫자패드), 패드는 장치 ID로 나눈다.
## 한 PC에 입력 장치 두 개로 돌아가는 구조라 스팀 Remote Play Together 에서도 그대로 된다.

signal device_kind_changed(kind: String)  # "kb" 또는 "pad"

const ACTIONS: Array[String] = ["left", "right", "jump", "quiet", "attack", "block", "sound"]
const DEADZONE := 0.25      # 스틱 무시 범위
const QUIET_TILT := 0.6     # 이보다 덜 기울이면 조용히 걷기
const TRIGGER_ON := 0.45    # 트리거를 이만큼 당기면 눌림

## 기본 배치. 키는 물리 키코드(자판 배열이 달라도 같은 자리).
const DEFAULTS := {
	"kb1": {
		"left": [{"key": KEY_A}],
		"right": [{"key": KEY_D}],
		"jump": [{"key": KEY_SPACE}],
		"quiet": [{"key": KEY_SHIFT}],
		"attack": [{"key": KEY_J}],
		"block": [{"key": KEY_K}],
		"sound": [{"key": KEY_L}],
	},
	"kb2": {
		"left": [{"key": KEY_LEFT}],
		"right": [{"key": KEY_RIGHT}],
		"jump": [{"key": KEY_UP}, {"key": KEY_KP_0}],
		"quiet": [{"key": KEY_DOWN}],
		"attack": [{"key": KEY_KP_1}],
		"block": [{"key": KEY_KP_2}],
		"sound": [{"key": KEY_KP_3}],
	},
	"pad": {
		"left": [{"button": JOY_BUTTON_DPAD_LEFT}, {"axis": JOY_AXIS_LEFT_X, "dir": -1}],
		"right": [{"button": JOY_BUTTON_DPAD_RIGHT}, {"axis": JOY_AXIS_LEFT_X, "dir": 1}],
		"jump": [{"button": JOY_BUTTON_A}],
		"quiet": [{"button": JOY_BUTTON_LEFT_SHOULDER}, {"axis": JOY_AXIS_TRIGGER_LEFT, "dir": 1}],
		"attack": [{"button": JOY_BUTTON_X}],
		"block": [{"button": JOY_BUTTON_B}],
		"sound": [{"button": JOY_BUTTON_Y}],
	},
}

const PAD_BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓",
	JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
}

var bindings := {}               # 실제로 쓰는 배치 (기본값 + 사용자 변경)
var slots: Array[InputSlot] = []
var p1_pad := -1                 # 1P 가 쓰는 패드 (-1 이면 키보드만)
var last_kind := "kb"            # 마지막으로 만진 장치 종류 (바위 글씨 표시에 쓴다)
var in_menu := true              # 메뉴에서 만진 패드는 곧바로 1P 패드가 된다


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100  # 플레이어보다 먼저 읽는다
	for i in 2:
		var s := InputSlot.new()
		s.index = i
		slots.append(s)
	slots[0].active = true
	slots[0].kb_layout = "kb1"
	_load_bindings()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func slot(index: int) -> InputSlot:
	return slots[index]


func _physics_process(_delta: float) -> void:
	for s in slots:
		if s.active:
			_read_slot(s)
		else:
			s.clear()


# ---------------------------------------------------------------- 읽기

func _read_slot(s: InputSlot) -> void:
	var pads := _pads_for(s)
	var state := {}
	for action in ACTIONS:
		var on := false
		if s.kb_layout != "" and _layout_pressed(s.kb_layout, action):
			on = true
		if not on:
			for pad in pads:
				if _pad_strength(pad, action) > 0.0:
					on = true
					break
		state[action] = on
	# 이동값: 키는 -1/1, 스틱은 기울인 정도까지 본다
	var move_value := 0.0
	var tilt := false
	if s.kb_layout != "":
		if _layout_pressed(s.kb_layout, "left"):
			move_value -= 1.0
		if _layout_pressed(s.kb_layout, "right"):
			move_value += 1.0
	if is_zero_approx(move_value):
		for pad in pads:
			var v := _pad_strength(pad, "right") - _pad_strength(pad, "left")
			if absf(v) > absf(move_value):
				move_value = v
		tilt = absf(move_value) > 0.0 and absf(move_value) < QUIET_TILT
	s.set_state(state, clampf(move_value, -1.0, 1.0), tilt)


func _pads_for(s: InputSlot) -> Array[int]:
	var result: Array[int] = []
	var pad := s.pad if s.index > 0 else p1_pad
	if pad >= 0 and Input.get_connected_joypads().has(pad):
		result.append(pad)
	return result


func _layout_pressed(layout: String, action: String) -> bool:
	for b in bindings.get(layout, {}).get(action, []):
		if b.has("key") and Input.is_physical_key_pressed(int(b["key"]) as Key):
			return true
	return false


## 패드 입력 세기 0..1. 버튼은 1, 축은 기울인 만큼.
func _pad_strength(pad: int, action: String) -> float:
	var best := 0.0
	for b in bindings.get("pad", {}).get(action, []):
		if b.has("button"):
			if Input.is_joy_button_pressed(pad, int(b["button"]) as JoyButton):
				return 1.0
		elif b.has("axis"):
			var axis := int(b["axis"])
			var v := Input.get_joy_axis(pad, axis as JoyAxis) * float(b.get("dir", 1))
			var limit := TRIGGER_ON if axis >= JOY_AXIS_TRIGGER_LEFT else DEADZONE
			if v > limit:
				best = maxf(best, v)
	return best


# ---------------------------------------------------------------- 장치 배정

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_set_kind("kb")
	elif event is InputEventJoypadButton and event.pressed:
		_touch_pad(event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_touch_pad(event.device)


## 패드를 만지면: 메뉴에서는 곧바로 1P 패드, 게임 중에는 1P 패드가 없을 때만 넘겨받는다.
func _touch_pad(device: int) -> void:
	_set_kind("pad")
	if slots[1].active and slots[1].pad == device:
		return
	if in_menu or p1_pad < 0 or not Input.get_connected_joypads().has(p1_pad):
		p1_pad = device


func _set_kind(kind: String) -> void:
	if kind != last_kind:
		last_kind = kind
		device_kind_changed.emit(kind)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == p1_pad:
		p1_pad = -1


# ---------------------------------------------------------------- 배치 저장/표시

func _load_bindings() -> void:
	bindings = DEFAULTS.duplicate(true)
	var saved: Dictionary = Settings.bindings
	for layout in bindings.keys():
		var user_layout = saved.get(layout, null)
		if typeof(user_layout) != TYPE_DICTIONARY:
			continue
		for action in ACTIONS:
			var list = user_layout.get(action, null)
			if typeof(list) == TYPE_ARRAY and not list.is_empty():
				bindings[layout][action] = list


## 표시용 이름. 패드를 쓰는 중이면 패드 버튼 이름을 돌려준다.
func action_label(action: String, player_index := 0) -> String:
	if last_kind == "pad" and player_index == 0:
		return binding_label("pad", action)
	var layout := slots[player_index].kb_layout
	if layout == "":
		return binding_label("pad", action)
	return binding_label(layout, action)


func binding_label(layout: String, action: String) -> String:
	var list: Array = bindings.get(layout, {}).get(action, [])
	if list.is_empty():
		return "-"
	return _one_label(list[0])


func _one_label(b: Dictionary) -> String:
	if b.has("key"):
		var keycode := int(b["key"]) as Key
		var shown := DisplayServer.keyboard_get_label_from_physical(keycode)
		if shown == KEY_NONE:
			shown = keycode
		return OS.get_keycode_string(shown)
	if b.has("button"):
		return PAD_BUTTON_NAMES.get(int(b["button"]), "버튼%d" % int(b["button"]))
	if b.has("axis"):
		var axis := int(b["axis"])
		var dir := int(b.get("dir", 1))
		match axis:
			JOY_AXIS_LEFT_X:
				return "L←" if dir < 0 else "L→"
			JOY_AXIS_LEFT_Y:
				return "L↑" if dir < 0 else "L↓"
			JOY_AXIS_TRIGGER_LEFT:
				return "LT"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT"
		return "축%d" % axis
	return "-"
