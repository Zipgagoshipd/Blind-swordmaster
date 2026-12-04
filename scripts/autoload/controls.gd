extends Node
## 입력 장치를 플레이어에 배정하고 매 물리 프레임 상태를 읽는다.
## 키보드는 두 배치(kb1: A/D 쪽, kb2: 방향키+숫자패드), 패드는 장치 ID로 나눈다.
## 한 PC에 입력 장치 두 개로 돌아가는 구조라 스팀 Remote Play Together 에서도 그대로 된다.

signal join_requested(kind: String, device: int)  # 2P 참여 ("kb2" 또는 "pad")
signal pause_requested(player_index: int)

const ACTIONS: Array[String] = ["left", "right", "down", "jump", "quiet", "attack", "block", "sound", "interact"]
const DEADZONE := 0.25      # 스틱 무시 범위
const QUIET_TILT := 0.6     # 이보다 덜 기울이면 조용히 걷기
const DOWN_TILT := 0.6      # 스틱을 이만큼 내려야 아래 (걷다가 살짝 처진 것은 무시)
const TRIGGER_ON := 0.45    # 트리거를 이만큼 당기면 눌림

## 기본 배치. 키는 물리 키코드(자판 배열이 달라도 같은 자리).
const DEFAULTS := {
	"kb1": {
		"left": [{"key": KEY_A}],
		"right": [{"key": KEY_D}],
		"down": [{"key": KEY_S}],
		"jump": [{"key": KEY_SPACE}],
		"quiet": [{"key": KEY_SHIFT}],
		"attack": [{"key": KEY_J}],
		"block": [{"key": KEY_K}],
		"sound": [{"key": KEY_L}],
		"interact": [{"key": KEY_E}],
	},
	"kb2": {
		"left": [{"key": KEY_LEFT}],
		"right": [{"key": KEY_RIGHT}],
		"down": [{"key": KEY_DOWN}],        # 조용히 걷기와 같은 키
		"jump": [{"key": KEY_UP}, {"key": KEY_KP_0}],
		"quiet": [{"key": KEY_DOWN}],
		"attack": [{"key": KEY_KP_1}, {"key": KEY_PERIOD}],
		"block": [{"key": KEY_KP_2}, {"key": KEY_SLASH}],
		"sound": [{"key": KEY_KP_3}, {"key": KEY_SEMICOLON}],
		"interact": [{"key": KEY_KP_5}, {"key": KEY_APOSTROPHE}],
	},
	"pad": {
		"left": [{"button": JOY_BUTTON_DPAD_LEFT}, {"axis": JOY_AXIS_LEFT_X, "dir": -1}],
		"right": [{"button": JOY_BUTTON_DPAD_RIGHT}, {"axis": JOY_AXIS_LEFT_X, "dir": 1}],
		"down": [{"button": JOY_BUTTON_DPAD_DOWN}, {"axis": JOY_AXIS_LEFT_Y, "dir": 1}],
		"jump": [{"button": JOY_BUTTON_A}],
		"quiet": [{"button": JOY_BUTTON_LEFT_SHOULDER}, {"axis": JOY_AXIS_TRIGGER_LEFT, "dir": 1}],
		"attack": [{"button": JOY_BUTTON_X}],
		"block": [{"button": JOY_BUTTON_B}],
		"sound": [{"button": JOY_BUTTON_Y}],
		"interact": [{"button": JOY_BUTTON_RIGHT_SHOULDER}],
	},
}

## 2P 참여 키 (키보드 오른쪽). 패드는 아무 패드의 시작(Menu) 버튼.
const JOIN_KEYS: Array[Key] = [KEY_KP_ENTER, KEY_ENTER]
const PAUSE_KEYS: Array[Key] = [KEY_ESCAPE]
const BACK_HOLD := 0.12          ## 휴대폰 뒤로 가기는 Esc 를 이만큼 누른 것으로 친다
## 키 바꾸기에서 쓸 수 없는 키 (일시정지, 2P 참여, 전체 화면)
const RESERVED_KEYS: Array[Key] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F11]

const LAYOUTS: Array[String] = ["kb1", "kb2", "pad"]
const LAYOUT_NAMES := {"kb1": "키보드 1P", "kb2": "키보드 2P", "pad": "패드"}
const ACTION_NAMES := {
	"left": "왼쪽", "right": "오른쪽", "down": "아래", "jump": "뛰기", "quiet": "조용히 걷기",
	"attack": "공격", "block": "막기", "sound": "소리 내기", "interact": "상호작용",
}

## 글자로 적기 어려운 키는 짧은 기호로
const KEY_NAMES := {
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_PERIOD: ".", KEY_COMMA: ",", KEY_SLASH: "/", KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]",
	KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BACKSLASH: "\\", KEY_QUOTELEFT: "`",
	KEY_KP_ADD: "Num+", KEY_KP_SUBTRACT: "Num-", KEY_KP_MULTIPLY: "Num*",
	KEY_KP_DIVIDE: "Num/", KEY_KP_PERIOD: "Num.",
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
var in_menu := true              # 메뉴에서 만진 패드는 곧바로 1P 패드가 된다
var touch_seen := OS.has_feature("mobile")   # 화면을 만진 적이 있나 (그러면 화면 단추를 보인다)
var touch_last := OS.has_feature("mobile")   # 마지막으로 쓴 것이 화면인가 (그러면 누를 키 이름을 보이지 않는다)
var touch_held := {}             # 화면 단추로 누르고 있는 동작 (1P)
var touch_move := 0.0            # 화면 단추의 좌우 (-1, 0, 1)

var _back_hold := 0.0            # 휴대폰 뒤로 가기를 Esc 로 누르고 있는 남은 시간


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
	get_tree().root.go_back_requested.connect(go_back)
	show_cursor(false)


## 휴대폰의 뒤로 가기는 Esc 를 잠깐 누른 것과 같다 (게임 중이면 멈춤, 메뉴에서는 돌아가기)
func go_back() -> void:
	if _back_hold > 0.0:
		return
	_back_hold = BACK_HOLD
	_press_escape(true)


func _process(delta: float) -> void:
	if _back_hold > 0.0:
		_back_hold -= delta
		if _back_hold <= 0.0:
			_press_escape(false)


func _press_escape(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = down
	Input.parse_input_event(ev)


## 마우스 커서는 메뉴에서 마우스를 움직일 때만 보인다. 키나 패드를 만지거나 게임이 다시 돌면 숨는다.
func show_cursor(on: bool) -> void:
	var m := Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != m:
		Input.mouse_mode = m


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
		if not on and s.index == 0 and touch_held.get(action, false):
			on = true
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
	if is_zero_approx(move_value) and s.index == 0:
		move_value = touch_move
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
			var limit := DEADZONE
			if axis >= JOY_AXIS_TRIGGER_LEFT:
				limit = TRIGGER_ON
			elif axis == JOY_AXIS_LEFT_Y:
				limit = DOWN_TILT
			if v > limit:
				best = maxf(best, v)
	return best


# ---------------------------------------------------------------- 장치 배정

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_seen = true
		touch_last = true
		return
	if event is InputEventMouseMotion:
		show_cursor(in_menu or get_tree().paused)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		show_cursor(false)
		var key := (event as InputEventKey).physical_keycode
		if _back_hold <= 0.0:
			touch_last = false
		if in_menu:
			return
		if PAUSE_KEYS.has(key):
			pause_requested.emit(0)
		elif JOIN_KEYS.has(key) and not slots[1].active:
			join_requested.emit("kb2", -1)
	elif event is InputEventJoypadButton and event.pressed:
		show_cursor(false)
		touch_last = false
		var device: int = event.device
		if (event as InputEventJoypadButton).button_index == JOY_BUTTON_START and not in_menu:
			if device == p1_pad:
				pause_requested.emit(0)
			elif slots[1].active and slots[1].pad == device:
				pause_requested.emit(1)
			elif not slots[1].active:
				join_requested.emit("pad", device)
			return
		_touch_pad(device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_touch_pad(event.device)


## 2P 자리를 연다. kind 가 "kb2" 면 오른쪽 키보드, "pad" 면 그 패드.
func join_slot(kind: String, device: int) -> InputSlot:
	var s := slots[1]
	s.active = true
	s.kb_layout = "kb2" if kind == "kb2" else ""
	s.pad = device if kind == "pad" else -1
	s.clear()
	return s


func leave_slot() -> void:
	var s := slots[1]
	s.active = false
	s.kb_layout = ""
	s.pad = -1
	s.clear()


## 패드를 만지면: 메뉴에서는 곧바로 1P 패드, 게임 중에는 1P 패드가 없을 때만 넘겨받는다.
func _touch_pad(device: int) -> void:
	if slots[1].active and slots[1].pad == device:
		return
	if in_menu or p1_pad < 0 or not Input.get_connected_joypads().has(p1_pad):
		p1_pad = device


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	if device == p1_pad:
		p1_pad = -1
	if slots[1].active and slots[1].pad == device:
		# 2P 패드가 빠지면 일시정지를 불러 2P 가 고를 수 있게 한다
		pause_requested.emit(1)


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


## 키 하나를 바꾼다. 같은 배치에서 그 키를 쓰던 동작과는 서로 맞바꾼다.
## 패드의 왼쪽·오른쪽은 스틱이 늘 함께 듣는다.
func set_binding(layout: String, action: String, b: Dictionary) -> void:
	var list: Array = bindings[layout][action]
	var old_first: Dictionary = list[0] if not list.is_empty() else {}
	for other in ACTIONS:
		if other == action:
			continue
		var others: Array = bindings[layout][other]
		for i in others.size():
			if same_binding(others[i], b):
				if old_first.is_empty() or same_binding(old_first, b):
					others.remove_at(i)
				else:
					others[i] = old_first
				break
		if others.is_empty():
			others.append(DEFAULTS[layout][other][0])
	var fresh: Array = [b]
	if layout == "pad" and (action == "left" or action == "right"):
		for e in list:
			if e.has("axis"):
				fresh.append(e)
	bindings[layout][action] = fresh
	save_bindings()


## 한 배치를 처음 상태로
func reset_layout(layout: String) -> void:
	bindings[layout] = DEFAULTS[layout].duplicate(true)
	save_bindings()


func save_bindings() -> void:
	Settings.bindings = bindings.duplicate(true)
	Settings.save_settings()


static func same_binding(a: Dictionary, b: Dictionary) -> bool:
	if a.has("key") and b.has("key"):
		return int(a["key"]) == int(b["key"])
	if a.has("button") and b.has("button"):
		return int(a["button"]) == int(b["button"])
	if a.has("axis") and b.has("axis"):
		return int(a["axis"]) == int(b["axis"]) and int(a.get("dir", 1)) == int(b.get("dir", 1))
	return false


## 다른 키보드 배치(1P↔2P)가 이 키를 쓰고 있나. 한 키보드를 같이 쓰니 겹치면 안 된다.
func key_taken_by_other(layout: String, keycode: Key) -> bool:
	var other := "kb2" if layout == "kb1" else "kb1"
	for action in ACTIONS:
		for e in bindings[other][action]:
			if e.has("key") and int(e["key"]) == keycode:
				return true
	return false


## 그 사람이 지금 쓰는 장치(패드가 있으면 패드)에서 이 동작의 첫 키 이름. 화면에 누를 키를 보여 줄 때 쓴다.
func action_label(s: InputSlot, action: String) -> String:
	if s.index == 0 and touch_last:
		return ""   # 화면 단추로 하는 중이면 키 이름은 보이지 않는다
	var pad := s.pad if s.index > 0 else p1_pad
	if pad >= 0 and Input.get_connected_joypads().has(pad):
		var buttons: Array = bindings["pad"][action]
		if not buttons.is_empty():
			return _one_label(buttons[0])
	if s.kb_layout != "":
		var keys: Array = bindings[s.kb_layout][action]
		if not keys.is_empty():
			return _one_label(keys[0])
	return ""


## 설정 화면에 쓰는 글자: 그 동작에 묶인 것 모두
func binding_text(layout: String, action: String) -> String:
	var parts: PackedStringArray = []
	for e in bindings.get(layout, {}).get(action, []):
		parts.append(_one_label(e))
	return " · ".join(parts)


func _one_label(b: Dictionary) -> String:
	if b.has("key"):
		var keycode := int(b["key"]) as Key
		# 숫자패드는 짧게 (Num2)
		if keycode >= KEY_KP_0 and keycode <= KEY_KP_9:
			return "Num%d" % (keycode - KEY_KP_0)
		# 자판 배열에 맞는 글자 (화면 없는 실행에서는 물을 수 없다)
		var shown := keycode
		if DisplayServer.get_name() != "headless":
			shown = DisplayServer.keyboard_get_label_from_physical(keycode)
			if shown == KEY_NONE:
				shown = keycode
		if KEY_NAMES.has(shown):
			return KEY_NAMES[shown]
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
