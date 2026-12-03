class_name HintStone
extends Node2D
## 바위 글씨: 비석에 새긴 짧은 글. 소리가 닿아 비석이 드러날 때만 읽힌다.
## 글 속의 {attack} 같은 자리에는 지금 쓰는 장치의 키 이름이 들어간다.

const TEX := preload("res://assets/sprites/hint_stone.png")
const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const HOLD := 2.8          ## 한 번 드러나면 이만큼에 걸쳐 흐려진다
const WRAP := 150.0        ## 이보다 길면 두 줄로
const ACTIONS: Array[String] = ["attack", "block", "sound", "jump", "quiet"]
const EDGE := 4.0          ## 화면 끝에서 띄우는 거리

var text := ""

var _shown := 0.0
var _lines: Array[String] = []
var _label: Node2D


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = TEX
	s.offset = Vector2(0, -14)
	add_child(s)
	_label = Node2D.new()
	_label.z_index = 110   # 가림막 위: 드러났을 때는 또렷하게 읽힌다
	_label.visible = false
	_label.draw.connect(_draw_label)
	add_child(_label)
	_refresh()
	Controls.device_kind_changed.connect(_on_device_changed)


func _process(delta: float) -> void:
	var lit := 0.0
	if SoundVision.current:
		lit = SoundVision.current.light_at(global_position + Vector2(0, -14))
	var want := clampf((lit - 0.12) * 2.5, 0.0, 1.0)
	if want > _shown:
		if _shown <= 0.0:
			_refresh()
		_shown = want
	else:
		_shown = maxf(0.0, _shown - delta / HOLD)
	_label.visible = _shown > 0.01
	_label.modulate.a = _shown
	if _label.visible:
		_label.queue_redraw()   # 화면이 움직이면 글 자리도 다시 맞춘다


func _on_device_changed(_kind: String) -> void:
	_refresh()


## 키 이름을 채우고 길면 가운데쯤의 빈칸에서 나눈다.
func _refresh() -> void:
	var t := text
	for action in ACTIONS:
		t = t.replace("{%s}" % action, _key_name(action))
	_lines.clear()
	if FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x <= WRAP:
		_lines.append(t)
	else:
		var mid := t.length() / 2
		var cut := -1
		for d in mid:
			if mid + d < t.length() and t[mid + d] == " ":
				cut = mid + d
				break
			if mid - d >= 0 and t[mid - d] == " ":
				cut = mid - d
				break
		if cut < 0:
			_lines.append(t)
		else:
			_lines.append(t.substr(0, cut).strip_edges())
			_lines.append(t.substr(cut).strip_edges())
	_label.queue_redraw()


## 1P 키, 2P 가 있으면 2P 키도 함께
func _key_name(action: String) -> String:
	var k := Controls.action_label(action, 0)
	if Controls.slot(1).active:
		k += "/" + Controls.action_label(action, 1)
	return k


## 비석 위 가운데에 쓰되, 비석이 화면 안에 있는데 글이 화면 끝에 걸리면 잘리지 않게 안쪽으로 민다.
func _draw_label() -> void:
	var vp := get_viewport()
	var screen_left := (vp.get_canvas_transform().affine_inverse() * Vector2.ZERO).x - global_position.x
	var screen_right := screen_left + vp.get_visible_rect().size.x
	var stone_on_screen := screen_left <= 0.0 and screen_right >= 0.0
	var y := -36.0 - (_lines.size() - 1) * 13.0
	for line in _lines:
		var w := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var x := -w * 0.5
		if stone_on_screen:
			x = clampf(x, screen_left + EDGE, maxf(screen_left + EDGE, screen_right - EDGE - w))
		var at := Vector2(roundf(x), y)
		_label.draw_string(FONT, at + Vector2(1, 1), line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color("050508"))
		_label.draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color("eef2f4"))
		y += 13.0
