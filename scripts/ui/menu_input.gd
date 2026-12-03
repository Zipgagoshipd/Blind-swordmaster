class_name MenuInput
extends RefCounted
## 메뉴 조작. 키보드(방향키·WASD, Enter·Space·J, Esc·K)와 꽂힌 패드 전부(십자키·왼쪽 스틱, A, B)를 함께 읽는다.
## 매 프레임 poll() 이 동작 하나를 돌려준다. 방향은 누르고 있으면 잠시 뒤부터 되풀이된다.
## 메뉴가 열릴 때 이미 눌려 있던 것(메뉴를 연 Esc 같은)은 한 번 뗄 때까지 무시한다.

const REPEAT_DELAY := 0.36
const REPEAT_EVERY := 0.09
const STICK := 0.55

const ORDER: Array[String] = ["up", "down", "left", "right", "accept", "back", "start", "prev", "next"]
const REPEATS: Array[String] = ["up", "down", "left", "right"]

const KEYS := {
	"up": [KEY_UP, KEY_W],
	"down": [KEY_DOWN, KEY_S],
	"left": [KEY_LEFT, KEY_A],
	"right": [KEY_RIGHT, KEY_D],
	"accept": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J],
	"back": [KEY_ESCAPE, KEY_BACKSPACE, KEY_K],
	"start": [],
	"prev": [KEY_Q],
	"next": [KEY_E],
}
const PAD_BUTTONS := {
	"up": [JOY_BUTTON_DPAD_UP],
	"down": [JOY_BUTTON_DPAD_DOWN],
	"left": [JOY_BUTTON_DPAD_LEFT],
	"right": [JOY_BUTTON_DPAD_RIGHT],
	"accept": [JOY_BUTTON_A],
	"back": [JOY_BUTTON_B],
	"start": [JOY_BUTTON_START],
	"prev": [JOY_BUTTON_LEFT_SHOULDER],
	"next": [JOY_BUTTON_RIGHT_SHOULDER],
}

var _held := {}    ## 동작 → 누른 채 지난 시간 (음수면 떼기 전까지 무시)
var _next := {}    ## 동작 → 다음 되풀이 시각


## 지금 눌려 있는 것은 뗄 때까지 무시한다.
func reset() -> void:
	_held.clear()
	_next.clear()
	for a in ORDER:
		if is_down(a):
			_held[a] = -1.0


func poll(delta: float) -> String:
	var result := ""
	for a in ORDER:
		if not is_down(a):
			_held.erase(a)
			continue
		if not _held.has(a):
			_held[a] = 0.0
			_next[a] = REPEAT_DELAY
			if result == "":
				result = a
			continue
		var t: float = _held[a]
		if t < 0.0:
			continue
		t += delta
		_held[a] = t
		if REPEATS.has(a) and t >= float(_next[a]):
			_next[a] = float(_next[a]) + REPEAT_EVERY
			if result == "":
				result = a
	return result


func is_down(action: String) -> bool:
	for k in KEYS[action]:
		if Input.is_physical_key_pressed(k):
			return true
	for pad in Input.get_connected_joypads():
		for b in PAD_BUTTONS[action]:
			if Input.is_joy_button_pressed(pad, b):
				return true
		match action:
			"up":
				if Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y) < -STICK:
					return true
			"down":
				if Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y) > STICK:
					return true
			"left":
				if Input.get_joy_axis(pad, JOY_AXIS_LEFT_X) < -STICK:
					return true
			"right":
				if Input.get_joy_axis(pad, JOY_AXIS_LEFT_X) > STICK:
					return true
	return false

