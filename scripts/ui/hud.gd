class_name Hud
extends Control
## 화면 구석의 작은 표시: 체력 구슬과 기술 대기 시간, 오른쪽 위에 남은 요괴 수.
## 1P 는 왼쪽 위, 2P 는 오른쪽 위 (남은 요괴 수 아래). 그 밖에는 쓰러진 동료 위의 작은 고리 하나뿐.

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
const LIGHT := Color("eef2f4")
const REVIVE_DOTS := 10
const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const COUNT_LABEL := "남은 요괴 수 : "

var fade := 0.0        ## 화면 전체를 덮는 검은 막 (다시 시작할 때)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if Stage.current:
		_draw_remaining(Stage.current.remaining_enemies())
		for p in Stage.current.players:
			if is_instance_valid(p):
				_draw_player(p)
				if p.downed:
					_draw_revive(p)
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0196, 0.0196, 0.0314, fade))


func _draw_player(p: Player) -> void:
	var right := p.player_index == 1
	var col := p.color()
	var bead_w := 9
	var x0 := 6 if not right else int(size.x) - 6 - p.max_hp * bead_w + 2
	var y0 := 6 if not right else 22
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


## 오른쪽 위: "남은 요괴 수 : N". 다 잡으면 숫자가 호박색으로 바뀐다.
func _draw_remaining(n: int) -> void:
	var num := str(n)
	var w_label := FONT.get_string_size(COUNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var w_num := FONT.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var x := roundf(size.x - 6.0 - w_label - w_num)
	var base := 4.0 + FONT.get_ascent(FONT_SIZE)
	var num_col := SoundVision.COL_ENV if n == 0 else SoundVision.COL_ENEMY
	# 어두운 그림자를 한 칸 깔아 어떤 바탕에서도 읽힌다
	for off in [Vector2(1, 1), Vector2(0, 1)]:
		FONT.draw_string(get_canvas_item(), Vector2(x, base) + off, COUNT_LABEL + num, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE, Color(0.02, 0.02, 0.03, 0.9))
	FONT.draw_string(get_canvas_item(), Vector2(x, base), COUNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, LIGHT)
	FONT.draw_string(get_canvas_item(), Vector2(x + w_label, base), num, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, num_col)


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
					pc = LIGHT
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
