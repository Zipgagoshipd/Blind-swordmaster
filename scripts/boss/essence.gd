class_name Essence
extends Node2D
## 쓰러진 대왕 요괴의 몸속 정수. 호박빛으로 은은히 맥박치며 울린다 (그 울림에 쓰러진 몸이 드러난다).
## 1P 가 곁에서 상호작용 키를 누르면 위에 "정수를 드시겠습니까?" 가 뜨고, 한 번 더 누르면 마신다.
## 마당에 요괴가 남아 있으면 아직 손이 닿지 않는다 (둔하게 울리기만 한다).

const QUESTION := "정수를 드시겠습니까?"
const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const GLOW := Color("ffd27a")
const CORE := Color("fff6dc")
const INK := Color(0.02, 0.02, 0.03)
const REACH := Vector2(48.0, 40.0)   ## 이 안에 서 있어야 손이 닿는다 (쓰러진 몸의 발밑에서)
const LEAVE := 60.0                  ## 이만큼 멀어지면 물음이 사라진다
const HUM_EVERY := 2.2
const APPEAR := 1.2                  ## 처음 드러나는 데 걸리는 시간
const ABSORB := 0.9                  ## 마실 때 정수가 사람에게 날아드는 시간
const FEET := 12.0                   ## 정수에서 쓰러진 몸의 발밑까지

var body: Enemy                      ## 쓰러진 대왕 요괴
var asking := false                  ## 물음이 떠 있나
var drunk := false

var _t := 0.0
var _hum := 0.5
var _ask_t := 0.0
var _home := Vector2.ZERO
var _drinker: Player
var _absorb := 0.0
var _gone := false
var _motes: StoryMotes
var _prompt: Control


func _ready() -> void:
	_home = global_position
	z_index = 130     # 소리 가림막 위: 어둠 속에서도 정수의 빛은 보인다
	_motes = StoryMotes.new()
	add_child(_motes)
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_prompt = Control.new()
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_prompt.draw.connect(_draw_prompt)
	layer.add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	_ask_t += delta
	if drunk:
		_absorb_tick(delta)
	else:
		_hum -= delta
		if _hum <= 0.0:
			_hum = HUM_EVERY
			_resonate()
		global_position.y = _home.y + roundf(sin(_t * 2.2) * 1.5)
		if randf() < delta * 5.0:
			_motes.burst(Rect2(-5.0, -4.0, 10.0, 8.0), 1, GLOW, 10.0, 1.4)
		_listen()
	queue_redraw()
	_prompt.queue_redraw()


## 정수가 울린다: 둘레가 호박빛으로 드러나고 쓰러진 몸이 보인다
func _resonate() -> void:
	if SoundVision.current:
		SoundVision.current.emit(global_position, SoundVision.Ch.ENV, 5.0, 0.8)
	Sfx.play_at("purify", global_position, -16.0, 0.62)
	if is_instance_valid(body):
		body.reveal(0.75, 1.6, SoundVision.COL_ENV)


## 1P 의 상호작용 키: 처음은 물음, 물음이 떠 있을 때 한 번 더면 마신다
func _listen() -> void:
	if Stage.current == null or Stage.current.players.is_empty() or _t < APPEAR:
		return
	var p := Stage.current.players[0]
	var d := (p.global_position - (_home + Vector2(0.0, FEET))).abs()
	if asking and (p.downed or d.x > LEAVE or d.y > REACH.y * 1.5):
		asking = false
	if p.downed or p.control_lock > 0.0 or not p.input.just_pressed("interact"):
		return
	if d.x > REACH.x or d.y > REACH.y:
		return
	if asking:
		_drink(p)
	elif Stage.current.remaining_enemies() > 0:
		# 요괴가 남아 있으면 정수가 손을 밀어낸다
		Sfx.play_at("clang_block", global_position, -10.0, 0.5)
		_resonate()
	else:
		asking = true
		_ask_t = 0.0
		Sfx.play("ui_move", -4.0, 0.9, "SFX")


func _drink(p: Player) -> void:
	drunk = true
	asking = false
	_drinker = p
	_absorb = 0.0
	p.facing = 1 if global_position.x > p.global_position.x else -1
	Sfx.play_at("revive", global_position, -2.0, 0.8)
	Stage.current.drink_essence()


## 정수가 마시는 사람의 가슴으로 날아들어 스며든다
func _absorb_tick(delta: float) -> void:
	if _gone:
		return
	_absorb = minf(1.0, _absorb + delta / ABSORB)
	var to := _home
	if is_instance_valid(_drinker):
		to = _drinker.global_position + Vector2(0.0, -14.0)
	var k := _absorb * _absorb * (3.0 - 2.0 * _absorb)
	global_position = _home.lerp(to, k).round()
	if randf() < delta * 30.0:
		_motes.burst(Rect2(-3.0, -3.0, 6.0, 6.0), 1, CORE, 6.0, 0.8)
	if _absorb >= 1.0:
		_gone = true
		Fx.flash(global_position, GLOW, 14.0, true)
		_motes.burst(Rect2(-8.0, -10.0, 16.0, 16.0), 24, GLOW, 26.0, 1.6)


func _draw() -> void:
	if _gone:
		return
	var a := clampf(_t / APPEAR, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	var r := 1.0 - _absorb * 0.5
	draw_circle(Vector2.ZERO, (10.0 + 2.0 * pulse) * r, Color(GLOW, 0.06 * a))
	draw_circle(Vector2.ZERO, (6.0 + 1.0 * pulse) * r, Color(GLOW, 0.14 * a))
	draw_circle(Vector2.ZERO, 3.0 * r, Color(GLOW, 0.6 * a))
	draw_rect(Rect2(-1.0, -1.0, 2.0, 2.0), Color(CORE, a))


## 쓰러진 몸 위에 뜨는 물음과 키
func _draw_prompt() -> void:
	if not asking:
		return
	var a := clampf(_ask_t / 0.25, 0.0, 1.0)
	var screen := (get_viewport().get_canvas_transform() * (_home + Vector2(0.0, -34.0))).round()
	screen.y += roundf((1.0 - a) * 3.0)
	var key := Controls.action_label(Controls.slot(0), "interact")
	var text_w := FONT.get_string_size(QUESTION, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var key_w := 0.0
	if key != "":
		key_w = FONT.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 6.0
	var gap := 5.0 if key != "" else 0.0
	var total := text_w + gap + key_w
	var x := roundf(screen.x - total * 0.5)
	var base := screen.y
	var ci := _prompt.get_canvas_item()
	# 바탕: 어두운 띠와 위아래 가는 호박빛 줄
	var band := Rect2(x - 6.0, base - FONT.get_ascent(FONT_SIZE) - 4.0, total + 12.0, FONT.get_height(FONT_SIZE) + 6.0)
	_prompt.draw_rect(band, Color(INK, 0.78 * a))
	_prompt.draw_rect(Rect2(band.position, Vector2(band.size.x, 1.0)), Color(GLOW, 0.5 * a))
	_prompt.draw_rect(Rect2(band.position + Vector2(0.0, band.size.y - 1.0), Vector2(band.size.x, 1.0)), Color(GLOW, 0.5 * a))
	FONT.draw_string(ci, Vector2(x, base) + Vector2(1.0, 1.0), QUESTION, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(INK, a))
	FONT.draw_string(ci, Vector2(x, base), QUESTION, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(CORE, a))
	if key == "":
		return
	# 키 모양 테두리 안에 키 이름
	var kx := x + text_w + gap
	var cap := Rect2(kx, base - FONT.get_ascent(FONT_SIZE) - 1.0, key_w, FONT.get_height(FONT_SIZE) + 1.0)
	_prompt.draw_rect(cap, Color(GLOW, 0.9 * a), false, 1.0)
	_prompt.draw_rect(Rect2(cap.position + Vector2(1.0, cap.size.y), Vector2(cap.size.x - 1.0, 1.0)), Color(GLOW, 0.4 * a))
	FONT.draw_string(ci, Vector2(kx + 3.0, base), key, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(GLOW, a))
