class_name MenuList
extends Control
## 글자만으로 된 메뉴. 고른 줄은 청백에 양옆(또는 왼쪽) 짧은 먹선, 나머지는 회색, 못 고르는 줄은 더 어둡게.
## centered 면 가운데 정렬(처음 화면), 아니면 두 칸 정렬(왼쪽 이름, 오른쪽 값).
## 줄 하나는 Dictionary:
##   id      알아보는 이름
##   text    보이는 글자
##   kind    "button" 누르기 / "toggle" 켬·끔 / "slider" 0..1 열 칸 / "choice" 좌우로 고르는 글자
##   value   toggle 은 bool, slider 는 float, choice 는 보이는 글자
##   enabled 못 고르면 false
##   note    고르고 있을 때 아래에 보여 줄 짧은 설명

signal chosen(id: String)
signal adjusted(id: String, step: int)
signal cancelled
signal start_pressed
signal paged(step: int)

const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const COL_ON := Color("bfe3ff")
const COL_OFF := Color("7d7d8c")
const COL_DISABLED := Color("34343f")
const SLIDER_CELLS := 10
const FOCUS_GUARD_MS := 300   ## 창을 다시 눌러 돌아온 첫 클릭은 메뉴를 누르지 않는다

var items: Array[Dictionary] = []
var index := 0
var active := true
var centered := true
var row_h := 15
var top := 0.0
var label_x := 0.0      ## 두 칸 정렬: 이름의 왼쪽
var value_x := 0.0      ## 두 칸 정렬: 값의 오른쪽 끝
var alpha := 1.0        ## 나타나고 사라질 때
var waiting_row := -1   ## 키 바꾸기에서 입력을 기다리는 줄 (값 자리에 "누르세요")
var input := MenuInput.new()

var _blink := 0.0
var _focus_ms := -100000


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 목록을 바꾼다. keep 이 참이면 같은 id 의 줄을 계속 고르고 있게 한다.
func set_items(list: Array[Dictionary], keep := true) -> void:
	var old_id := current_id() if keep else ""
	items = list
	index = 0
	if old_id != "":
		for i in items.size():
			if items[i]["id"] == old_id:
				index = i
				break
	if not _enabled(index):
		_move(1, false)
	queue_redraw()


## 조작을 받기 시작한다. 지금 눌려 있는 키는 뗄 때까지 무시.
func activate() -> void:
	active = true
	input.reset()


func current_id() -> String:
	if index < 0 or index >= items.size():
		return ""
	return items[index]["id"]


func current_item() -> Dictionary:
	if index < 0 or index >= items.size():
		return {}
	return items[index]


func select(id: String) -> void:
	for i in items.size():
		if items[i]["id"] == id:
			index = i
			queue_redraw()
			return


func set_value(id: String, value) -> void:
	for it in items:
		if it["id"] == id:
			it["value"] = value
	queue_redraw()


func _process(delta: float) -> void:
	_blink += delta
	if is_visible_in_tree():
		queue_redraw()
	# 키 바꾸기에서 입력을 기다리는 동안은 메뉴를 움직이지 않는다
	if not active or waiting_row >= 0 or not is_visible_in_tree() or items.is_empty():
		return
	match input.poll(delta):
		"up":
			_move(-1, true)
		"down":
			_move(1, true)
		"left":
			_adjust(-1)
		"right":
			_adjust(1)
		"accept":
			_accept()
		"back":
			cancelled.emit()
		"start":
			start_pressed.emit()
		"prev":
			paged.emit(-1)
		"next":
			paged.emit(1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_ms = Time.get_ticks_msec()


## 마우스: 가리키면 고르고, 왼쪽 단추로 누르고, 오른쪽 단추로 뒤로 간다.
func _input(event: InputEvent) -> void:
	if not active or waiting_row >= 0 or not is_visible_in_tree() or items.is_empty():
		return
	var button := event as InputEventMouseButton
	if button != null and (not button.pressed or Time.get_ticks_msec() - _focus_ms < FOCUS_GUARD_MS):
		return
	if button != null and button.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		cancelled.emit()
		return
	var click := button != null and button.button_index == MOUSE_BUTTON_LEFT
	if not (event is InputEventMouseMotion or click):
		return
	var mouse: Vector2 = (make_input_local(event) as InputEventMouse).position
	var row := _row_at(mouse)
	if row < 0 or not _enabled(row):
		return
	if row != index:
		index = row
		Sfx.play("drip", -14.0, randf_range(1.15, 1.3))
	if not click:
		return
	get_viewport().set_input_as_handled()
	if items[row].get("kind", "button") == "slider":
		_slider_click(items[row], mouse.x)
	else:
		_accept()


## 칸을 누르면 그 칸까지 채운다. 이미 채워진 끝 칸을 누르면 한 칸 비운다. 이름을 누르면 고르기만.
func _slider_click(it: Dictionary, x: float) -> void:
	var x0 := value_x - SLIDER_CELLS * 4 + 1
	if x < x0 - 2.0:
		return
	var filled := roundi(clampf(float(it.get("value", 0.0)), 0.0, 1.0) * SLIDER_CELLS)
	var want := clampi(floori((x - x0) / 4.0) + 1, 1, SLIDER_CELLS)
	if want == filled:
		want -= 1
	if want != filled:
		_adjust(want - filled)


## 그 자리에 있는 줄 (없으면 -1)
func _row_at(p: Vector2) -> int:
	var i := floori((p.y - top) / row_h)
	if i < 0 or i >= items.size():
		return -1
	if centered:
		var w := FONT.get_string_size(items[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		if absf(p.x - size.x * 0.5) > w * 0.5 + 12.0:
			return -1
	elif p.x < label_x - 12.0 or p.x > value_x + 6.0:
		return -1
	return i


func _enabled(i: int) -> bool:
	return i >= 0 and i < items.size() and items[i].get("enabled", true)


func _move(step: int, with_sound: bool) -> void:
	if items.is_empty():
		return
	var i := index
	for n in items.size():
		i = wrapi(i + step, 0, items.size())
		if _enabled(i):
			break
	if i != index:
		index = i
		if with_sound:
			Sfx.play("drip", -14.0, randf_range(1.15, 1.3))
		queue_redraw()


func _adjust(step: int) -> void:
	var it := current_item()
	if it.is_empty() or not it.get("enabled", true):
		return
	var kind: String = it.get("kind", "button")
	if kind == "toggle" or kind == "slider" or kind == "choice":
		adjusted.emit(it["id"], step)
		queue_redraw()


func _accept() -> void:
	var it := current_item()
	if it.is_empty() or not it.get("enabled", true):
		return
	var kind: String = it.get("kind", "button")
	if kind == "toggle" or kind == "choice":
		adjusted.emit(it["id"], 1)
	elif kind == "button":
		chosen.emit(it["id"])
	queue_redraw()


# ---------------------------------------------------------------- 그리기

func _draw() -> void:
	if alpha <= 0.0:
		return
	var ascent := FONT.get_ascent(FONT_SIZE)
	for i in items.size():
		var it := items[i]
		var y := floorf(top + i * row_h)
		var selected := i == index and active
		var col := COL_OFF
		if not it.get("enabled", true):
			col = COL_DISABLED
		elif selected:
			col = COL_ON
		col.a *= alpha
		var text: String = it["text"]
		var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var x := floorf((size.x - w) * 0.5) if centered else label_x
		draw_string(FONT, Vector2(x, y + ascent), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
		var mid := y + floorf(FONT_SIZE * 0.5)
		if selected:
			draw_rect(Rect2(x - 9, mid, 5, 1), col)
			if centered:
				draw_rect(Rect2(x + w + 4, mid, 5, 1), col)
		if not centered:
			_draw_value(it, i, y, ascent, col, selected)


func _draw_value(it: Dictionary, i: int, y: float, ascent: float, col: Color, selected: bool) -> void:
	var kind: String = it.get("kind", "button")
	if i == waiting_row:
		if fmod(_blink, 0.8) < 0.55:
			_right_text("누르세요", y, ascent, COL_ON * Color(1, 1, 1, alpha))
		return
	match kind:
		"toggle":
			_right_text("켬" if it.get("value", false) else "끔", y, ascent, col)
		"choice":
			_right_text(str(it.get("value", "")), y, ascent, col)
		"slider":
			var filled := roundi(clampf(float(it.get("value", 0.0)), 0.0, 1.0) * SLIDER_CELLS)
			var x0 := value_x - SLIDER_CELLS * 4 + 1
			for k in SLIDER_CELLS:
				var c := col if k < filled else COL_DISABLED * Color(1, 1, 1, alpha)
				draw_rect(Rect2(x0 + k * 4, y + 3, 3, 6), c)
		_:
			if it.has("value") and str(it["value"]) != "":
				var c := col if selected else COL_OFF * Color(1, 1, 1, alpha)
				_right_text(str(it["value"]), y, ascent, c)


func _right_text(text: String, y: float, ascent: float, col: Color) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(FONT, Vector2(floorf(value_x - w), y + ascent), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
