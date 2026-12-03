extends Control
## 끝 화면: 검은 바탕에 제목, 이번 판 기록. 아무 키나 누르면 처음 화면으로.

const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const LIGHT := Color("eef2f4")
const LINE := Color("7d7d8c")
const DIM := Color("34343f")
const P1 := Color("bfe3ff")

var _t := 0.0
var _rows: Array[PackedStringArray] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Controls.in_menu = true
	_rows = [
		PackedStringArray(["벤 적", str(Game.kills)]),
		PackedStringArray(["소리 없이 벤 적", str(Game.assassinations)]),
		PackedStringArray(["막아 낸 칼", str(Game.parries)]),
		PackedStringArray(["쓰러진 횟수", str(Game.deaths)]),
		PackedStringArray(["걸린 시간", Game.time_text()]),
	]
	Sfx.play("checkpoint_bell", -8.0, 0.7)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _t < 2.5:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if pressed:
		set_process_unhandled_input(false)
		Sfx.play("ui_select", -4.0)
		Game.to_title()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050508"))
	var cx := size.x * 0.5
	var a := clampf(_t / 1.2, 0.0, 1.0)
	_center(Vector2(cx, 44), "청검", LIGHT, a, 24)
	var w := 64.0 * clampf((_t - 0.4) / 1.0, 0.0, 1.0)
	draw_rect(Rect2(roundf(cx - w * 0.5), 52, roundf(w), 1), Color(LINE, a))
	_center(Vector2(cx, 68), "끝", LINE, a, 12)
	var b := clampf((_t - 1.4) / 0.8, 0.0, 1.0)
	var y := 96.0
	for row in _rows:
		draw_string(FONT, Vector2(cx - 74, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(LINE, b))
		var vw := FONT.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(FONT, Vector2(roundf(cx + 74 - vw), y), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(P1, b))
		y += 13.0
	if _t > 2.5:
		var blink := 0.55 + 0.45 * sin(_t * 2.4)
		_center(Vector2(cx, 172), "아무 키나 누르면 처음으로", DIM.lerp(LINE, blink), 1.0, 12)


func _center(at: Vector2, text: String, col: Color, a: float, font_size: int) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(FONT, Vector2(roundf(at.x - w * 0.5), at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(col, a))
