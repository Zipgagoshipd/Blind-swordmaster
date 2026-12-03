class_name Hud
extends Control
## 화면 구석의 작은 표시: 체력 구슬과 기술 대기 시간만.
## 1P 는 왼쪽 위, 2P 는 오른쪽 위. 그 밖에는 쓰러진 동료 위의 작은 고리 하나뿐.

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

var fade := 0.0        ## 화면 전체를 덮는 검은 막 (다시 시작할 때)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if Stage.current:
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
