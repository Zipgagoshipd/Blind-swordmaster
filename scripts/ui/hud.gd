class_name Hud
extends Control
## 화면 구석의 작은 표시: 체력 구슬과 기술 대기 시간만.
## 1P 는 왼쪽 위, 2P 는 오른쪽 위. 그 밖의 글자나 아이콘은 띄우지 않는다.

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
