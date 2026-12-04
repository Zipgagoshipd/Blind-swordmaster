class_name TouchControls
extends Control
## 휴대폰 화면 단추 (1P). 처음으로 화면을 만졌거나 휴대폰에서 돌 때만 보인다.
##   왼쪽 아래: 좌우 칸과 아래 칸 (아래 칸을 누른 채 뛰면 발판 아래로)
##   오른쪽 아래: 뛰기, 공격(길게 누르면 발도), 막기, 소리 내기, 상호작용
##   왼쪽 판 곁: 조용히 걷기 (누를 때마다 켜고 끈다) / 위 가운데: 멈춤
## 여러 손가락을 따로 따라가서 걸으면서 뛰고 베는 것이 된다. 멈춘 동안에는 숨고 손을 뗀 것으로 친다.

const COL := Color(0.78, 0.86, 0.96)
const STICK := Rect2(0, 104, 104, 76)       ## 이 둘레를 누르면 모두 판으로 친다
const PAD_C := Vector2(52, 136)             ## 좌우 칸 사이 가운데
const DOWN_BOX := Rect2(35, 152, 34, 24)    ## 아래 칸
const STICK_DEAD := 5.0                     ## 판 가운데서 이만큼은 서 있는다
const SLOP := 6.0                           ## 단추 둘레로 이만큼 더 넓게 받는다
const BUTTONS := {
	"jump": {"at": Vector2(294, 152), "r": 15.0},
	"attack": {"at": Vector2(258, 160), "r": 13.0},
	"block": {"at": Vector2(298, 116), "r": 12.0},
	"sound": {"at": Vector2(262, 126), "r": 11.0},
	"interact": {"at": Vector2(227, 148), "r": 10.0},
	"quiet": {"at": Vector2(118, 152), "r": 10.0},
	"pause": {"at": Vector2(160, 12), "r": 8.0},
}

var _fingers := {}          ## 손가락 번호 → 화면 위치
var _held := {}             ## 지금 누르고 있는 단추
var _move := 0.0
var _quiet := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	_fingers.clear()
	_apply()


func _process(_delta: float) -> void:
	var show := Controls.touch_seen and not get_tree().paused
	if show != visible:
		visible = show
		if not show:
			_fingers.clear()
			_refresh()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_fingers[t.index] = t.position
		else:
			_fingers.erase(t.index)
		_refresh()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _fingers.has(d.index):
			_fingers[d.index] = d.position
			_refresh()


## 손가락마다 무엇을 누르고 있는지 다시 본다
func _refresh() -> void:
	var held := {}
	var move := 0.0
	for idx in _fingers:
		var p: Vector2 = _fingers[idx]
		# 판은 왼쪽 아래 전부 (화면이 길어 생긴 가장자리 검은 띠까지)
		if p.x < STICK.end.x and p.y >= STICK.position.y:
			if _in_down(p):
				held["down"] = true
				continue
			var dx := p.x - PAD_C.x
			if absf(dx) > STICK_DEAD:
				move = signf(dx)
			continue
		var b := _button_at(p)
		if b != "":
			held[b] = true
	for b in held:
		if not _held.has(b):
			_pressed(b)
	_held = held
	_move = move
	_apply()


## 아래 칸 (둘레를 조금 넓게, 화면 아래 끝까지)
func _in_down(p: Vector2) -> bool:
	return absf(p.x - DOWN_BOX.get_center().x) <= DOWN_BOX.size.x * 0.5 + 2.0 \
		and p.y >= DOWN_BOX.position.y - 2.0


## 새로 누른 순간에만 하는 일: 조용히 걷기 켜고 끄기, 멈춤
func _pressed(b: String) -> void:
	if b == "quiet":
		_quiet = not _quiet
	elif b == "pause":
		Controls.pause_requested.emit(0)


func _apply() -> void:
	var state := {}
	for action in Controls.ACTIONS:
		state[action] = _held.has(action)
	state["left"] = _move < 0.0
	state["right"] = _move > 0.0
	state["quiet"] = _quiet
	Controls.touch_held = state
	Controls.touch_move = _move


## 가장 가까운 단추 (둘레를 조금 넓게 받는다)
func _button_at(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for b in BUTTONS:
		var d := p.distance_to(BUTTONS[b]["at"])
		if d <= float(BUTTONS[b]["r"]) + SLOP and d < best_d:
			best = b
			best_d = d
	return best


# ---------------------------------------------------------------- 그리기

func _draw() -> void:
	_draw_stick()
	for b in BUTTONS:
		var on: bool = _held.has(b) or (b == "quiet" and _quiet)
		var at: Vector2 = BUTTONS[b]["at"]
		var r: float = BUTTONS[b]["r"]
		draw_circle(at, r, Color(COL, 0.22 if on else 0.08))
		draw_arc(at, r, 0.0, TAU, 32, Color(COL, 0.6 if on else 0.3), 1.0)
		_icon(b, at.round(), Color(COL, 0.95 if on else 0.55))


func _draw_stick() -> void:
	for side in [-1, 1]:
		var on := signf(_move) == float(side)
		var box := Rect2(PAD_C.x + (2.0 if side > 0 else -36.0), PAD_C.y - 12.0, 34.0, 24.0)
		_pad_box(box, on)
		# 화살표: 끝이 바깥(가는 쪽)을 본다
		var tip := Vector2(box.get_center().x + side * 3.0, box.get_center().y).round()
		for k in 7:
			draw_rect(Rect2(tip.x - side * k, tip.y - k, 1, k * 2 + 1), Color(COL, 0.95 if on else 0.5))
	# 아래 칸: 끝이 아래를 보는 화살표
	var down := _held.has("down")
	_pad_box(DOWN_BOX, down)
	var tip := Vector2(DOWN_BOX.get_center().x, DOWN_BOX.get_center().y + 3.0).round()
	for k in 7:
		draw_rect(Rect2(tip.x - k, tip.y - k, k * 2 + 1, 1), Color(COL, 0.95 if down else 0.5))


func _pad_box(box: Rect2, on: bool) -> void:
	draw_rect(box, Color(COL, 0.2 if on else 0.07))
	draw_rect(box, Color(COL, 0.55 if on else 0.28), false, 1.0)


## 단추 그림: 글자 없이 모양으로만
func _icon(b: String, at: Vector2, col: Color) -> void:
	match b:
		"jump":
			for k in 5:
				draw_rect(Rect2(at.x - k, at.y - 4 + k, 1, 2), col)
				draw_rect(Rect2(at.x + k, at.y - 4 + k, 1, 2), col)
			for k in 5:
				draw_rect(Rect2(at.x - k, at.y + 1 + k, 1, 2), Color(col, col.a * 0.6))
				draw_rect(Rect2(at.x + k, at.y + 1 + k, 1, 2), Color(col, col.a * 0.6))
		"attack":
			# 비스듬한 칼날과 손잡이
			for k in 10:
				draw_rect(Rect2(at.x - 4 + k, at.y + 4 - k, 1, 1), col)
				draw_rect(Rect2(at.x - 3 + k, at.y + 4 - k, 1, 1), Color(col, col.a * 0.5))
			draw_rect(Rect2(at.x - 6, at.y + 3, 3, 1), col)
			draw_rect(Rect2(at.x - 5, at.y + 4, 1, 3), col)
		"block":
			# 방패: 위는 반듯하고 아래로 갈수록 좁아진다
			for row in 11:
				var half := 4 if row < 6 else 4 - (row - 5)
				if half < 0:
					break
				draw_rect(Rect2(at.x - half, at.y - 5 + row, 1, 1), col)
				draw_rect(Rect2(at.x + half, at.y - 5 + row, 1, 1), col)
			draw_rect(Rect2(at.x - 4, at.y - 5, 9, 1), col)
			draw_rect(Rect2(at.x, at.y - 3, 1, 6), Color(col, col.a * 0.6))
		"sound":
			# 퍼지는 소리
			draw_rect(Rect2(at.x - 1, at.y - 1, 2, 2), col)
			draw_arc(at, 4.0, -0.9, 0.9, 8, col, 1.0)
			draw_arc(at, 7.0, -0.8, 0.8, 10, Color(col, col.a * 0.7), 1.0)
			draw_arc(at, 4.0, PI - 0.9, PI + 0.9, 8, col, 1.0)
			draw_arc(at, 7.0, PI - 0.8, PI + 0.8, 10, Color(col, col.a * 0.7), 1.0)
		"interact":
			# 손바닥 위의 구슬
			draw_rect(Rect2(at.x - 1, at.y - 4, 3, 3), col)
			draw_rect(Rect2(at.x - 4, at.y + 1, 9, 1), col)
			draw_rect(Rect2(at.x - 5, at.y, 1, 1), col)
			draw_rect(Rect2(at.x + 5, at.y, 1, 1), col)
		"quiet":
			# 발자국 둘 (왼발은 조금 아래)
			_footprint(at + Vector2(-5, -3), col, true)
			_footprint(at + Vector2(1, -6), col, false)
		"pause":
			draw_rect(Rect2(at.x - 3, at.y - 3, 2, 7), col)
			draw_rect(Rect2(at.x + 1, at.y - 3, 2, 7), col)


## 발자국 하나: 발가락, 발바닥, 오목한 데, 뒤꿈치. left 면 좌우를 뒤집는다.
const FOOT := ["x.x.", "....", "xxxx", "xxxx", ".xxx", ".xx.", ".xxx", ".xxx", "..x."]


func _footprint(o: Vector2, col: Color, left: bool) -> void:
	for row in FOOT.size():
		var line: String = FOOT[row]
		for i in line.length():
			if line[i] == "x":
				var x := (line.length() - 1 - i) if left else i
				draw_rect(Rect2(o.x + x, o.y + row, 1, 1), col)
