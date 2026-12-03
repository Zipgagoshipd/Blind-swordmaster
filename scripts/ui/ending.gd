extends Control
## 끝 화면: 검은 바탕에 제목 글씨만 천천히 떠올랐다가 머문다.
## 잠시 뒤에는 아무 키나 눌러 처음 화면으로 가고, 가만히 두어도 저절로 돌아간다.

const LOGO := preload("res://assets/sprites/title_logo.png")
const BACK := Color("050508")
const LIGHT := Color("eef2f4")
const LINE := Color("7d7d8c")
const RISE := 2.4          ## 글씨가 다 떠오르기까지
const SKIP_AFTER := 2.5    ## 이보다 먼저 누른 키는 무시 (마지막 싸움에서 누르던 키)
const AUTO_BACK := 14.0    ## 가만히 두면 이만큼 뒤 처음 화면으로

var _t := 0.0
var _leaving := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Controls.in_menu = true
	Sfx.play("checkpoint_bell", -8.0, 0.7)


func _process(delta: float) -> void:
	_t += delta
	if _t >= AUTO_BACK:
		_back()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _t < SKIP_AFTER:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if pressed:
		_back()


func _back() -> void:
	if _leaving:
		return
	_leaving = true
	set_process_unhandled_input(false)
	Sfx.play("ui_select", -4.0)
	Game.to_title()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var a := clampf(_t / RISE, 0.0, 1.0)
	var at := ((size - LOGO.get_size()) * 0.5 + Vector2(0.0, -6.0)).round()
	draw_texture(LOGO, at, Color(LIGHT, a * a))
	# 글씨 아래 붓으로 그은 가는 선이 가운데에서 양옆으로 번진다
	var w := 64.0 * clampf((_t - 0.8) / 1.4, 0.0, 1.0)
	var y := at.y + LOGO.get_size().y + 6.0
	draw_rect(Rect2(roundf(size.x * 0.5 - w * 0.5), y, roundf(w), 1), Color(LINE, a))
