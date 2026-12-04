class_name StoryPlayer
extends Node2D
## 이야기 장면을 차례로 보여 주는 틀. 무대(그린 배경이나 먹선 무대), 인물, 카메라, 글, 암전과 섬광을 맡는다.
## 무엇을 보여 줄지는 이 틀을 물려받은 scripts/story/story.gd 에 쓴다.
## 아무 키나 누르면 글이 넘어가고, Esc 나 패드의 Back 을 길게 누르면 이야기를 건너뛴다.
## 기다리는 일은 모두 프레임마다 확인하며 기다린다. 건너뛰면 남은 장면이 소리 없이 한꺼번에 지나간다.

const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const INK_SHOT := preload("res://scenes/story/ink_shot.tscn")
const SEPIA := preload("res://shaders/story_sepia.gdshader")
const VIEW := Vector2(320, 180)
const BLACK := Color("050508")
const COL_TEXT := Color("eef2f4")
const COL_NAME := Color("e8c070")
const COL_MARK := "ffcf6a"        ## *별표* 로 감싼 말의 색
const SKIP_HOLD := 0.8            ## Esc 를 이만큼 누르고 있으면 건너뛴다
const TYPE_SPEED := 30.0          ## 글이 찍히는 빠르기 (초당 글자)
## 뒷말을 꾸미는 말: 이 말 바로 뒤에서는 줄을 나누지 않는다 ("모든 / 것이" 처럼 떨어지면 어색하다)
const NO_BREAK_AFTER: Array[String] = ["모든", "그", "이", "저", "한", "온", "새", "옛", "몇", "어느", "무슨", "가장", "더",
	"아주", "매우", "제일", "내", "네", "제", "두", "세"]
const BOX_H := 46.0               ## 대사 칸 높이 (인물이 화면 아래에 서므로 글은 위에 둔다)
const NARR_Y := 8.0               ## 해설 글의 위치 (검은 화면에서는 한가운데)

## 점검용: 0 보다 크면 글이 다 찍히고 이만큼 지나면 저절로 넘어간다
static var auto_advance := 0.0

var skipping := false
var world: Node2D                 ## 지금 장면의 무대 (장면이 바뀌면 통째로 버린다)
var ink_shot: InkShot             ## 먹선 장면일 때만
var cam: Camera2D

var _advance := false
var _skip_hold := 0.0
var _bg_width := VIEW.x
var _shake := 0.0
var _flash_decay := 2.0
var _pan_from := 0.0
var _pan_to := 0.0
var _pan_t := 0.0
var _pan_len := 0.0
var _waiting := false             ## 글을 다 찍고 넘기기를 기다리는 중
var _caret_t := 0.0

var _fade: ColorRect
var _flash: ColorRect
var _sepia_mat: ShaderMaterial
var _sepia_rect: ColorRect
var _box: Control
var _name: Label
var _text: RichTextLabel
var _narr: RichTextLabel
var _narr_band: ColorRect
var _marks: Control               ## 넘기기 표시와 건너뛰기 고리


func _ready() -> void:
	Controls.in_menu = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	cam = Camera2D.new()
	cam.position = VIEW * 0.5
	add_child(cam)
	cam.make_current()
	_build_ui()


# ---------------------------------------------------------------- 화면 층

func _build_ui() -> void:
	var sepia_layer := _layer(3)
	_sepia_mat = ShaderMaterial.new()
	_sepia_mat.shader = SEPIA
	_sepia_mat.set_shader_parameter("amount", 0.0)
	_sepia_rect = _rect(sepia_layer, Color.WHITE)
	_sepia_rect.material = _sepia_mat
	_sepia_rect.visible = false

	var box_layer := _layer(6)
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	box_layer.add_child(_box)
	var panel := ColorRect.new()
	panel.color = Color(BLACK, 0.8)
	panel.size = Vector2(VIEW.x, BOX_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(panel)
	var line := ColorRect.new()
	line.color = Color(COL_NAME, 0.35)
	line.position = Vector2(0.0, BOX_H)
	line.size = Vector2(VIEW.x, 1.0)
	_box.add_child(line)
	_name = Label.new()
	_name.position = Vector2(14.0, 2.0)
	_name.add_theme_font_override("font", FONT)
	_name.add_theme_font_size_override("font_size", FONT_SIZE)
	_name.add_theme_color_override("font_color", COL_NAME)
	_box.add_child(_name)
	_text = _rich(Vector2(14.0, 17.0), Vector2(VIEW.x - 28.0, 30.0))
	_box.add_child(_text)

	var fade_layer := _layer(7)
	_fade = _rect(fade_layer, Color(BLACK, 1.0))
	_flash = _rect(fade_layer, Color(1, 1, 1, 0))

	var top := _layer(8)
	_narr_band = _rect(top, Color(BLACK, 0.62))
	_narr_band.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_narr_band.position = Vector2(0.0, NARR_Y - 4.0)
	_narr_band.size = Vector2(VIEW.x, 36.0)
	_narr_band.visible = false
	_narr = _rich(Vector2(16.0, 0.0), Vector2(VIEW.x - 32.0, 30.0))
	_narr.visible = false
	top.add_child(_narr)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	top.add_child(_marks)


func _layer(n: int) -> CanvasLayer:
	var l := CanvasLayer.new()
	l.layer = n
	add_child(l)
	return l


func _rect(parent: Node, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _rich(pos: Vector2, size_: Vector2) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.position = pos
	t.size = size_
	t.bbcode_enabled = true
	t.scroll_active = false
	t.autowrap_mode = TextServer.AUTOWRAP_OFF   # 줄은 _wrap 이 띄어쓰기에서 직접 나눈다
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("normal_font", FONT)
	t.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	t.add_theme_color_override("default_color", COL_TEXT)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	t.add_theme_constant_override("shadow_offset_x", 1)
	t.add_theme_constant_override("shadow_offset_y", 1)
	t.add_theme_constant_override("line_separation", 2)
	return t


# ---------------------------------------------------------------- 입력과 매 프레임

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode != KEY_ESCAPE:
			_advance = true
	elif event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
			_advance = true
	elif event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if b.pressed and b.button_index != JOY_BUTTON_BACK and b.button_index != JOY_BUTTON_START:
			_advance = true


func _process(delta: float) -> void:
	_update_skip(delta)
	if _pan_len > 0.0:
		_pan_t = minf(_pan_t + delta, _pan_len)
		var k := _pan_t / _pan_len
		cam.position.x = lerpf(_pan_from, _pan_to, k * k * (3.0 - 2.0 * k))
		if _pan_t >= _pan_len:
			_pan_len = 0.0
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * _flash_decay)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 14.0)
		cam.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)).round()
	else:
		cam.offset = Vector2.ZERO
	_caret_t += delta
	_marks.queue_redraw()


func _update_skip(delta: float) -> void:
	# Esc, 패드의 보기·메뉴 단추, 화면(마우스)을 길게 누르고 있으면 건너뛴다
	var hold := Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	for d in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(d, JOY_BUTTON_BACK) or Input.is_joy_button_pressed(d, JOY_BUTTON_START):
			hold = true
	if hold and not skipping:
		_skip_hold += delta
		if _skip_hold >= SKIP_HOLD:
			skip()
	else:
		_skip_hold = maxf(0.0, _skip_hold - delta * 2.0)


## 남은 장면을 건너뛴다: 화면을 검게 덮고, 기다리던 일이 모두 곧바로 끝난다
func skip() -> void:
	if skipping:
		return
	skipping = true
	_skip_hold = 0.0
	_fade.color = Color(BLACK, 1.0)
	_box.visible = false
	_narr.visible = false
	_narr_band.visible = false
	Sfx.play("ui_back", -6.0)


## 넘기기 표시 (글을 다 찍고 기다릴 때 깜빡이는 작은 세모)와 건너뛰기 고리
func _draw_marks() -> void:
	if _waiting and fmod(_caret_t, 1.0) < 0.6:
		var at := Vector2(VIEW.x - 14.0, BOX_H - 6.0) if _box.visible else Vector2(VIEW.x * 0.5, _narr.position.y + 30.0)
		_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, -2), at + Vector2(3, -2), at + Vector2(0, 1)]),
			Color(COL_TEXT, 0.8))
	if _skip_hold > 0.0:
		var c := Vector2(VIEW.x - 12.0, VIEW.y - 12.0)
		var k := clampf(_skip_hold / SKIP_HOLD, 0.0, 1.0)
		_marks.draw_arc(c, 5.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, Color(COL_TEXT, 0.85), 1.0)


# ---------------------------------------------------------------- 무대

## 그린 배경 한 장 (assets/story/bg_<name>.png). cam_x 는 화면 가운데가 볼 x.
func sight(bg: String, cam_x: float) -> void:
	_clear_stage()
	world = Node2D.new()
	add_child(world)
	move_child(world, 0)
	var s := Sprite2D.new()
	s.texture = load("res://assets/story/bg_%s.png" % bg)
	s.centered = false
	s.z_index = -50
	world.add_child(s)
	_bg_width = s.texture.get_width()
	look(cam_x)


## 먹선 무대: theme 의 땅을 cells 칸 너비로 깐다
func ink(theme: String, cells: int, cam_x := 160.0, bed := "wind_loop") -> void:
	_clear_stage()
	ink_shot = INK_SHOT.instantiate()
	add_child(ink_shot)
	move_child(ink_shot, 0)
	ink_shot.setup(theme, cells, bed if not skipping else "")
	world = ink_shot
	_bg_width = cells * LevelMap.TILE
	look(cam_x)


func _clear_stage() -> void:
	_pan_len = 0.0
	if world:
		world.queue_free()
	world = null
	ink_shot = null


## 인물 하나를 세운다 (face: 1 오른쪽, -1 왼쪽)
func actor(kind: String, x: float, y: float, face := 1, anim_name := "stand") -> StoryActor:
	var a := StoryActor.make(kind)
	a.position = Vector2(x, y)
	a.set_face(face)
	a.play(anim_name)
	if ink_shot:
		ink_shot.cast.add_child(a)
	else:
		world.add_child(a)
	return a


## 계속 깔리는 소리 (장면이 바뀌면 같이 사라진다)
func bed(sound_name: String, db: float) -> void:
	if skipping or world == null:
		return
	world.add_child(Sfx.make_bed(sound_name, db))


func sfx(sound_name: String, db := 0.0, pitch := 1.0) -> void:
	if not skipping:
		Sfx.play(sound_name, db, pitch, "SFX")


# ---------------------------------------------------------------- 카메라와 화면 효과

func _cam_x(x: float) -> float:
	return clampf(x, VIEW.x * 0.5, maxf(VIEW.x * 0.5, _bg_width - VIEW.x * 0.5))


## 카메라를 곧바로 x 로
func look(x: float) -> void:
	_pan_len = 0.0
	cam.position = Vector2(roundf(_cam_x(x)), VIEW.y * 0.5)


## 카메라를 천천히 x 로. wait 가 거짓이면 움직임만 걸어 두고 곧바로 다음으로 간다.
func pan(x: float, seconds: float, wait := true) -> void:
	_pan_from = cam.position.x
	_pan_to = _cam_x(x)
	_pan_t = 0.0
	_pan_len = maxf(seconds, 0.01)
	if wait:
		await until(func() -> bool: return _pan_len <= 0.0)


func panning() -> bool:
	return _pan_len > 0.0


## 화면을 alpha 만큼 덮는다 (1 이면 완전히 가린다). color 를 주면 그 색으로.
func fade(alpha: float, seconds: float, color := BLACK) -> void:
	var from := _fade.color
	if from.a <= 0.001:
		from = Color(color, 0.0)
	var t := 0.0
	while t < seconds and not skipping:
		await get_tree().process_frame
		t += get_process_delta_time()
		_fade.color = from.lerp(Color(color, alpha), clampf(t / seconds, 0.0, 1.0))
	_fade.color = Color(BLACK, 1.0) if skipping else Color(color, alpha)


## 화면을 곧바로 color 로 가린다 (끊어 넘기는 장면)
func cover(color := BLACK) -> void:
	_fade.color = Color(BLACK if skipping else color, 1.0)


## 화면이 번쩍인다 (strength 만큼 밝게 시작해 decay 빠르기로 사라진다)
func flash(color: Color, strength := 1.0, decay := 2.2) -> void:
	if skipping:
		return
	_flash.color = Color(color, strength)
	_flash_decay = decay


func shake(amount: float) -> void:
	if Settings.screen_shake and not skipping:
		_shake = maxf(_shake, amount)


## 바랜 빛 (지난 일). amount 0..1
func sepia(amount: float, seconds := 0.0) -> void:
	_sepia_rect.visible = true
	var from: float = _sepia_mat.get_shader_parameter("amount")
	var t := 0.0
	while t < seconds and not skipping:
		await get_tree().process_frame
		t += get_process_delta_time()
		_sepia_mat.set_shader_parameter("amount", lerpf(from, amount, clampf(t / seconds, 0.0, 1.0)))
	_sepia_mat.set_shader_parameter("amount", amount)
	_sepia_rect.visible = amount > 0.0


# ---------------------------------------------------------------- 기다리기

func wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds and not skipping:
		await get_tree().process_frame
		t += get_process_delta_time()


## cond 가 참이 될 때까지 (limit 초까지만)
func until(cond: Callable, limit := 30.0) -> void:
	var t := 0.0
	while not skipping and t < limit and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()


## a 가 x 까지 걸어가기를 기다린다
func walk(a: StoryActor, x: float, speed := 34.0, walk_anim := "walk", end_anim := "stand") -> void:
	a.walk_to(x, speed, walk_anim, end_anim)
	await until(func() -> bool: return not a.moving)


# ---------------------------------------------------------------- 글

## 해설: 화면 위 (dark 면 검은 화면 한가운데)에 한 줄씩
func narrate(text: String, dark := false) -> void:
	if skipping:
		return
	_narr.text = "[center]%s[/center]" % _markup(_wrap(text, _narr.size.x - 2.0))
	_narr.position.y = 82.0 if dark else NARR_Y
	_narr_band.visible = not dark
	_narr_band.size.y = _narr.get_content_height() + 8.0
	await _type_out(_narr)
	await _wait_advance()
	_narr.visible = false
	_narr_band.visible = false


## 대사: 아래 칸에 이름과 함께
func say(speaker: String, text: String) -> void:
	if skipping:
		return
	_name.text = speaker
	_text.text = _markup(_wrap(text, _text.size.x - 2.0))
	_box.visible = true
	await _type_out(_text)
	await _wait_advance()
	_box.visible = false


## 한 줄에 다 들어가지 않는 글을 나눈다. 한국어는 낱말 한가운데서 끊기면 어색하니 띄어쓰기에서만 나누고,
## 두 줄이면 쉼표·마침표 뒤나 두 줄 길이가 비슷해지는 자리를 고른다. 글에 줄바꿈이 있으면 그대로 둔다.
func _wrap(text: String, width: float) -> String:
	if text.contains("\n") or _width(text) <= width:
		return text
	var words := text.split(" ")
	var best := -1
	var best_score := INF
	for i in range(1, words.size()):
		var a := " ".join(words.slice(0, i))
		var b := " ".join(words.slice(i))
		var wa := _width(a)
		var wb := _width(b)
		if wa > width or wb > width:
			continue
		var score := absf(wa - wb)
		if ",.?!…".contains(a[a.length() - 1]):
			score -= width * 0.4
		if NO_BREAK_AFTER.has(words[i - 1]):
			score += width
		if score < best_score:
			best_score = score
			best = i
	if best > 0:
		return " ".join(words.slice(0, best)) + "\n" + " ".join(words.slice(best))
	# 두 줄로도 모자라면 앞에서부터 채운다
	var lines: PackedStringArray = []
	var line := ""
	for w in words:
		var next := w if line == "" else line + " " + w
		if line != "" and _width(next) > width:
			lines.append(line)
			line = w
		else:
			line = next
	lines.append(line)
	return "\n".join(lines)


## 글이 차지하는 너비 (색 표시 * 는 빼고 잰다)
func _width(text: String) -> float:
	return FONT.get_string_size(text.replace("*", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## *말* → 색을 입힌 말
func _markup(text: String) -> String:
	var parts := text.split("*")
	var out := ""
	for i in parts.size():
		out += ("[color=#%s]%s[/color]" % [COL_MARK, parts[i]]) if i % 2 == 1 else parts[i]
	return out


## 글을 한 자씩 찍는다. 찍는 중에 누르면 한꺼번에 다 보인다.
func _type_out(label: RichTextLabel) -> void:
	label.visible = true
	label.visible_characters = 0
	_advance = false
	var total := label.get_total_character_count()
	var shown := 0.0
	while shown < total and not skipping:
		await get_tree().process_frame
		if _advance:
			_advance = false
			break
		shown += TYPE_SPEED * get_process_delta_time()
		label.visible_characters = int(shown)
	label.visible_characters = -1


func _wait_advance() -> void:
	_advance = false
	_waiting = true
	_caret_t = 0.0
	var t := 0.0
	while not skipping:
		await get_tree().process_frame
		t += get_process_delta_time()
		if _advance or (auto_advance > 0.0 and t >= auto_advance):
			break
	_waiting = false
	_advance = false
