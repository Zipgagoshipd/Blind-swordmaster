class_name Hud
extends Control
## 화면 구석의 작은 표시: 체력 구슬과 기술 대기 시간만.
## 1P 는 왼쪽 위, 2P 는 오른쪽 위. 그 밖에는 쓰러진 동료 위의 작은 고리 하나뿐.
## 마당에 들어설 때 이름, 짧은 혼잣말과 끝의 대사는 화면 아래에 글자만 띄운다 (상자 없이).

signal lines_finished   ## say_lines 로 건 대사가 다 지나갔다

const BEAD := [
	"..###..",
	".#####.",
	"#######",
	"#######",
	"#######",
	".#####.",
	"..###..",
]
const DIM := Color("34343f")
const LINE := Color("7d7d8c")
const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const REVIVE_DOTS := 10
const HINT_RANGE := 72.0     ## 이만큼 가까이 오면 눌러야 할 키를 보여 준다

const TITLE_IN := 0.8
const TITLE_HOLD := 2.4
const TITLE_OUT := 1.0
const SAY_IN := 0.35
const SAY_OUT := 0.7
const SAY_WRAP := 290.0
const TEXT_DARK := Color("050508")
const TEXT_LIGHT := Color("eef2f4")

var fade := 0.0        ## 화면 전체를 덮는 검은 막 (다시 시작할 때)

var _chapter := ""
var _title := ""
var _title_t := -1.0
var _say_lines: Array[String] = []
var _say_color := Color.WHITE
var _say_t := 0.0
var _say_len := 0.0
var _queue: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	if _title_t >= 0.0:
		_title_t += delta
		if _title_t > TITLE_IN + TITLE_HOLD + TITLE_OUT:
			_title_t = -1.0
	if not _say_lines.is_empty():
		_say_t += delta
		if _say_t > _say_len + SAY_OUT:
			_say_lines.clear()
			_next_line()
	queue_redraw()


## 마당 이름 (가운데 위쪽에 잠깐)
func show_title(chapter: String, title: String) -> void:
	_chapter = chapter
	_title = title
	_title_t = 0.0


## 화면 아래 한 줄 (혼잣말). delay 만큼 기다렸다가 seconds 동안 보인다.
func say(text: String, color: Color, seconds := 3.0, delay := 0.0) -> void:
	_say_lines = _wrap(text)
	_say_color = color
	_say_len = seconds
	_say_t = -delay


## 여러 줄을 차례로 보여 준다. 다 지나가면 lines_finished.
## 줄마다 {"text": 글, "color": 색, "time": 초}
func say_lines(lines: Array[Dictionary]) -> void:
	_queue = lines.duplicate()
	if _say_lines.is_empty():
		_next_line()


func is_talking() -> bool:
	return not _say_lines.is_empty() or not _queue.is_empty()


func _next_line() -> void:
	if _queue.is_empty():
		lines_finished.emit()
		return
	var line: Dictionary = _queue.pop_front()
	say(line["text"], line["color"], float(line.get("time", 3.0)), 0.25)


func _wrap(text: String) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for word in text.split(" "):
		var next := word if cur == "" else cur + " " + word
		if cur != "" and FONT.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > SAY_WRAP:
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out


func _draw() -> void:
	if Stage.current:
		for p in Stage.current.players:
			if is_instance_valid(p):
				_draw_player(p)
				if p.downed:
					_draw_revive(p)
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0196, 0.0196, 0.0314, fade))
	if _title_t >= 0.0:
		_draw_title()
	if not _say_lines.is_empty() and _say_t > 0.0:
		_draw_say()


func _draw_player(p: Player) -> void:
	var right := p.player_index == 1
	var col := p.color()
	var bead_w := 9
	var x0 := 6 if not right else int(size.x) - 6 - p.max_hp * bead_w + 2
	var y0 := 6
	# 체력 구슬: 남은 것은 채우고, 잃은 것은 테두리만
	for k in p.max_hp:
		var filled := k < p.hp
		if right:
			filled = (p.max_hp - 1 - k) < p.hp
		var c := col if filled else DIM
		if p.downed and int(Time.get_ticks_msec() / 250) % 2 == 0:
			c = DIM
		_bead(Vector2i(x0 + k * bead_w, y0), c, filled)
	# 기술 대기: 소리(지팡이/방울)와 특수기
	var bar_y := y0 + 10
	var bx := x0 if not right else int(size.x) - 6 - 30
	_cooldown(Vector2i(bx, bar_y), p.sound_cooldown_ratio(), col)
	_cooldown(Vector2i(bx + 16, bar_y), p.special_cooldown_ratio(), col)


func _bead(at: Vector2i, c: Color, filled: bool) -> void:
	for y in BEAD.size():
		var row: String = BEAD[y]
		for x in row.length():
			if row[x] != "#":
				continue
			var edge: bool = y == 0 or y == BEAD.size() - 1 or x == 0 or x == row.length() - 1 \
				or row[x - 1] != "#" or row[x + 1] != "#" \
				or (y > 0 and BEAD[y - 1][x] != "#") or (y < BEAD.size() - 1 and BEAD[y + 1][x] != "#")
			if filled or edge:
				var pc := c
				if filled and x == 2 and y == 2:
					pc = Color.WHITE
				draw_rect(Rect2(at + Vector2i(x, y), Vector2.ONE), pc)


## 14칸짜리 가는 막대. 다 차면 밝게.
func _cooldown(at: Vector2i, ratio: float, c: Color) -> void:
	var ready := ratio <= 0.0
	var fill := int(round((1.0 - clampf(ratio, 0.0, 1.0)) * 14.0))
	draw_rect(Rect2(at, Vector2(14, 2)), DIM)
	if fill > 0:
		draw_rect(Rect2(at, Vector2(fill, 2)), c if ready else Color(c, 0.55))
	if ready:
		draw_rect(Rect2(at + Vector2i(-1, 0), Vector2(1, 2)), LINE)


## 쓰러진 동료 머리 위 염주 고리. 곁에서 막기를 누르고 있으면 알이 하나씩 찬다.
func _draw_revive(p: Player) -> void:
	var helper: Player = null
	for q in Stage.current.players:
		if q != p and is_instance_valid(q) and not q.downed:
			helper = q
	if helper == null:
		return
	var at := (get_viewport().get_canvas_transform() * (p.global_position + Vector2(0.0, -22.0))).round()
	var col := helper.color()
	var filled := int(floor(p.revive_progress * REVIVE_DOTS + 0.001))
	for k in REVIVE_DOTS:
		var a := -PI * 0.5 + TAU * float(k) / REVIVE_DOTS
		var dot := (at + Vector2(cos(a), sin(a)) * 6.0).round()
		if k < filled:
			draw_rect(Rect2(dot - Vector2.ONE, Vector2(2, 2)), col)
		else:
			draw_rect(Rect2(dot, Vector2.ONE), Color(col, 0.5))
	if helper.global_position.distance_to(p.global_position) > HINT_RANGE:
		return
	var text := Controls.action_label("block", helper.player_index) + " 길게"
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var base := Vector2(roundf(at.x - w * 0.5), at.y - 10.0)
	draw_string(FONT, base + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color("050508"))
	draw_string(FONT, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)


func _envelope(t: float, fade_in: float, hold: float, fade_out: float) -> float:
	if t < fade_in:
		return t / fade_in
	if t < fade_in + hold:
		return 1.0
	return clampf(1.0 - (t - fade_in - hold) / fade_out, 0.0, 1.0)


func _text(at: Vector2, text: String, col: Color, a: float, centered := true) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var pos := Vector2(roundf(at.x - w * 0.5) if centered else at.x, at.y)
	draw_string(FONT, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(TEXT_DARK, a))
	draw_string(FONT, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(col, a))


## 마당 이름: 작은 머리말, 이름, 그 아래 붓으로 그은 듯한 가는 선
func _draw_title() -> void:
	var a := _envelope(_title_t, TITLE_IN, TITLE_HOLD, TITLE_OUT)
	var cx := size.x * 0.5
	_text(Vector2(cx, 24), _chapter, LINE, a)
	_text(Vector2(cx, 40), _title, TEXT_LIGHT, a)
	var w := FONT.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 24.0
	var grow := clampf(_title_t / (TITLE_IN + 0.4), 0.0, 1.0)
	var x0 := roundf(cx - w * 0.5 * grow)
	draw_rect(Rect2(x0, 46, roundf(w * grow), 1), Color(LINE, a * 0.8))
	draw_rect(Rect2(x0 + 3, 47, maxf(roundf(w * grow) - 9, 0.0), 1), Color(DIM, a))


func _draw_say() -> void:
	var a := _envelope(_say_t, SAY_IN, maxf(_say_len - SAY_IN, 0.0), SAY_OUT)
	var y := size.y - 16.0 - (_say_lines.size() - 1) * 14.0
	for line in _say_lines:
		_text(Vector2(size.x * 0.5, y), line, _say_color, a)
		y += 14.0
