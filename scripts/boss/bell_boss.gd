class_name BellBoss
extends Node2D
## 종루의 범종 요괴. 다른 적처럼 보이지 않고, 웅웅거림과 공격 소리로만 드러난다.
##   흔들기: 밧줄 소리 0.4초 뒤 종이 진자처럼 바닥을 쓸고 지나간다. 때맞춰 막으면 종이 떨어져 한동안 굳는다.
##   내려찍기: 마지막으로 들린 소리 위로 미끄러져 가서 밧줄 소리 0.4초 뒤 떨어진다. 떨어진 종은 칠 수 있다.
##   울음: 낮게 웅웅거리다 크게 운다. 화면이 하얗게 드러나고 귀가 먹고, 바닥을 타고 충격이 퍼진다.
##   체력이 절반 아래면 더 자주 공격하고 흉내 요괴를 부른다.
## 쓰러뜨리면 맑은 종이 되어 호박색으로 웅웅거린다. 그 종을 치면 마지막 종소리와 함께 끝난다.

enum State { SLEEP, IDLE, SLIDE, PULL, SWEEP, BACK, CUE, DROP, DOWN, RISE, CHARGE, BROKEN, CLEANSED, RUNG }
enum Move { SWING, DROP, TOLL }

const TEX := preload("res://assets/sprites/temple_bell.png")
const MIMIC := preload("res://scenes/enemy/mimic.tscn")
const BODY := Vector2(34.0, 44.0)       ## 맞는 범위 (종 몸통)
const SPRITE_H := 48.0
const REST_DROP := 3.5                 ## 매달려 있을 때 종 밑이 바닥에서 몇 칸 위인가
const LAST_BELL_HOLD := 6.5            ## 마지막 종이 울린 뒤 끝 화면으로 넘어가기까지 (초)

@export var base_hp := 10
@export var coop_bonus_hp := 4
@export var slide_speed := 110.0
@export var swing_angle := 0.95        ## 흔들기 최대 각도 (라디안)
@export var pull_time := 0.9
@export var sweep_time := 0.6
@export var back_time := 0.8
@export var cue_time := 0.4            ## 규칙: 공격 0.4초 전 신호
@export var charge_time := 1.1
@export var down_time := 1.5
@export var rise_time := 0.9
@export var idle_time := 1.7
@export var summon_every := 18.0

var hang_cell := Vector2i.ZERO         ## 맵의 @ 자리 (종을 매단 대들보 바로 아래)
var max_hp := 10
var hp := 10
var state := State.SLEEP
var phase := 1

var _pivot := Vector2.ZERO             ## 밧줄이 매달린 점 (대들보를 따라 움직인다)
var _home_x := 0.0
var _floor_y := 0.0
var _left := 0.0
var _right := 0.0
var _rest_len := 0.0                   ## 매달린 밧줄 길이 (종 윗면까지)
var _swing_len := 0.0                  ## 흔들 때 밧줄 길이 (종 밑이 바닥을 스친다)
var _bell_top := Vector2.ZERO          ## 지금 종 윗면 가운데
var _t := 0.0                          ## 지금 상태가 된 뒤 지난 시간
var _move := Move.DROP
var _angle := 0.0
var _dir := 1.0                        ## 흔들기 방향
var _target := Vector2.ZERO
var _heard_at := -100.0
var _since_toll := 0
var _summon_cd := 0.0
var _hum := 0.0
var _trail := 0.0
var _fall_v := 0.0
var _hit := {}
var _summoned: Array[Enemy] = []
var _coop := false
var _eye_shut := 0.0

var _body: Sprite2D
var _rope: Line2D


func _ready() -> void:
	add_to_group("enemies")
	_body = Sprite2D.new()
	_body.texture = TEX
	_body.hframes = 3
	_body.visible = false      # 보통 적처럼 잔상으로만 보인다
	add_child(_body)
	_rope = Line2D.new()
	_rope.width = 2.0
	_rope.default_color = Color(0.7, 0.7, 0.7)
	_rope.points = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	add_child(_rope)
	_measure_arena()
	max_hp = base_hp
	hp = max_hp
	if SoundVision.current:
		SoundVision.current.add_listener(self)
	if Stage.current:
		Stage.current.respawned.connect(_reset)
	_place_bell()


func _exit_tree() -> void:
	if SoundVision.current:
		SoundVision.current.remove_listener(self)


## 대들보, 바닥, 양쪽 벽을 맵에서 찾는다.
func _measure_arena() -> void:
	var map := Stage.current.map
	var tile := float(LevelMap.TILE)
	_pivot = Vector2((hang_cell.x + 0.5) * tile, hang_cell.y * tile)
	_home_x = _pivot.x
	var y := hang_cell.y
	while y < map.height and not map.is_solid(hang_cell.x, y):
		y += 1
	_floor_y = y * tile
	var row := y - 1
	var x := hang_cell.x
	while x > 0 and not map.is_solid(x - 1, row):
		x -= 1
	_left = x * tile
	x = hang_cell.x
	while x < map.width - 1 and not map.is_solid(x + 1, row):
		x += 1
	_right = (x + 1) * tile
	_rest_len = (_floor_y - REST_DROP * tile - SPRITE_H) - _pivot.y
	_swing_len = (_floor_y - 3.0 - SPRITE_H) - _pivot.y


# ---------------------------------------------------------------- 매 프레임

func _physics_process(delta: float) -> void:
	_t += delta
	_eye_shut = maxf(0.0, _eye_shut - delta)
	_update_coop()
	match state:
		State.SLEEP:
			_sleep()
		State.IDLE:
			_idle(delta)
		State.SLIDE:
			_slide(delta)
		State.PULL:
			_pull(delta)
		State.SWEEP:
			_sweep(delta)
		State.BACK:
			_back()
		State.CUE:
			_cue()
		State.DROP:
			_drop(delta)
		State.DOWN:
			_down()
		State.RISE:
			_rise()
		State.CHARGE:
			_charge(delta)
		State.BROKEN:
			_broken()
		State.CLEANSED:
			_cleansed(delta)
		State.RUNG:
			_rung()
	_place_bell()


func _set_state(s: State) -> void:
	state = s
	_t = 0.0


## 종 위치를 밧줄 끝에 맞춘다. 이 노드 자체도 종 한가운데를 따라간다 (막기 방향 계산용).
func _place_bell() -> void:
	global_position = center()
	_body.global_position = _bell_top + Vector2(0.0, SPRITE_H * 0.5)
	_body.frame = 2 if state == State.CLEANSED or state == State.RUNG else (1 if _eye_shut > 0.0 else 0)
	_rope.points = PackedVector2Array([to_local(_pivot), to_local(_bell_top)])


func _hanging_top() -> Vector2:
	return _pivot + Vector2(0.0, _rest_len)


# ---------------------------------------------------------------- 상태들

## 아무도 종루에 오르지 않았다
func _sleep() -> void:
	_bell_top = _hanging_top()
	for p in _players():
		if _in_arena(p.global_position):
			_wake()
			return


func _wake() -> void:
	_coop = Stage.current.players.size() > 1
	max_hp = base_hp + (coop_bonus_hp if _coop else 0)
	hp = max_hp
	phase = 1
	_since_toll = 0
	_summon_cd = summon_every
	_target = _nearest_player_pos()
	_set_state(State.IDLE)
	_t = -0.6
	_make_sound("bell_hum", 8.0, 0.9, 0.0, -2.0)


## 매달려 웅웅거리며 다음 공격을 고른다.
func _idle(delta: float) -> void:
	var sway := sin(Time.get_ticks_msec() * 0.0021) * 2.0
	_bell_top = _hanging_top() + Vector2(sway, 0.0)
	_hum -= delta
	if _hum <= 0.0:
		_hum = 1.3 if phase == 1 else 0.9
		_make_sound("", 6.0, 0.7, 0.0, 0.0)
	_summon_cd -= delta
	if _t < (idle_time if phase == 1 else idle_time * 0.6):
		return
	if phase == 2 and _summon_cd <= 0.0 and _alive_summons() < 2:
		_summon()
		_summon_cd = summon_every
		_t = 0.0
		return
	_choose_move()


func _choose_move() -> void:
	_refresh_target()
	var options: Array[Move] = [Move.DROP, Move.DROP]
	if absf(_target.x - _pivot.x) < 150.0:
		options.append(Move.SWING)
		options.append(Move.SWING)
	if _since_toll >= (2 if phase == 1 else 1):
		options.append(Move.TOLL)
		options.append(Move.TOLL)
	_move = options[randi() % options.size()]
	match _move:
		Move.TOLL:
			_since_toll = 0
			_set_state(State.CHARGE)
			_make_sound("bell_hum", 6.0, 0.9, 0.0, 0.0)
		_:
			_since_toll += 1
			_set_state(State.SLIDE)
			Sfx.play_at("creak", _pivot, -6.0, randf_range(0.9, 1.1))


## 대들보를 따라 소리 난 곳 위로 미끄러진다.
func _slide(delta: float) -> void:
	var goal := clampf(_target.x, _left + 24.0, _right - 24.0)
	_pivot.x = move_toward(_pivot.x, goal, slide_speed * (1.0 if phase == 1 else 1.35) * delta)
	_bell_top = _hanging_top()
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.35
		_reveal(0.5, 0.8)
	if absf(_pivot.x - goal) < 1.0 or _t > 2.2:
		if _move == Move.SWING:
			_dir = 1.0 if randf() < 0.5 else -1.0
			_set_state(State.PULL)
			Sfx.play_at("creak", _bell_top, -3.0)
		else:
			_set_state(State.CUE)
			_make_sound("rope_snap", 5.0, 0.9, 0.0, 0.0)


## 흔들기 준비: 한쪽으로 들어 올린다. 0.4초 전에 밧줄 소리.
func _pull(delta: float) -> void:
	var k := clampf(_t / pull_time, 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	_angle = -_dir * swing_angle * ease_k
	var length := lerpf(_rest_len, _swing_len, ease_k)
	_bell_top = _pivot + Vector2(sin(_angle), cos(_angle)) * length
	if _t - delta < pull_time - cue_time and _t >= pull_time - cue_time:
		_make_sound("rope_snap", 5.0, 0.9, 0.0, 0.0)
	if _t >= pull_time:
		_hit.clear()
		_set_state(State.SWEEP)
		_trail = 0.0


## 바닥을 쓸고 지나간다.
func _sweep(delta: float) -> void:
	var k := clampf(_t / sweep_time, 0.0, 1.0)
	_angle = -_dir * swing_angle * cos(k * PI)
	_bell_top = _pivot + Vector2(sin(_angle), cos(_angle)) * _swing_len
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.05
		_reveal(0.75, 0.6)
	if absf(_angle) < swing_angle * 0.7:
		for p in _players():
			if _hit.has(p) or not hurt_rect().intersects(p.hurt_rect()):
				continue
			_hit[p] = true
			var result := p.receive_attack(self, 1, center())
			if result == Player.Defense.PARRIED:
				_parried()
				return
	if _t >= sweep_time:
		_set_state(State.BACK)


## 흔들고 나서 제자리로
func _back() -> void:
	var k := clampf(_t / back_time, 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	_angle = _dir * swing_angle * (1.0 - ease_k)
	var length := lerpf(_swing_len, _rest_len, ease_k)
	_bell_top = _pivot + Vector2(sin(_angle), cos(_angle)) * length
	if _t >= back_time:
		_angle = 0.0
		_set_state(State.IDLE)


## 흔들던 종을 막아 세웠다: 밧줄이 엉켜 종이 바닥으로 떨어진다.
func _parried() -> void:
	_angle = 0.0
	_pivot.x = clampf(_bell_top.x, _left + 24.0, _right - 24.0)
	_fall_v = 60.0
	_hit = {"parried": true}
	_set_state(State.DROP)
	_make_sound("clang_parry", 12.0, 1.0, 0.0, 0.0)
	Fx.hitstop(0.12)
	Fx.shake(4.0)
	Fx.flash(center(), SoundVision.COL_FLASH, 12.0, true)


## 떨어지기 직전의 떨림
func _cue() -> void:
	_bell_top = _hanging_top() + Vector2(randf_range(-1.0, 1.0), 0.0).round()
	if _t >= cue_time:
		_fall_v = 0.0
		_hit.clear()
		_set_state(State.DROP)


## 떨어진다. 밑에 있으면 맞는다.
func _drop(delta: float) -> void:
	_fall_v += 1500.0 * delta
	_bell_top.x = _pivot.x
	_bell_top.y = minf(_bell_top.y + _fall_v * delta, _floor_y - SPRITE_H)
	if not _hit.has("parried"):
		for p in _players():
			if _hit.has(p) or not hurt_rect().intersects(p.hurt_rect()):
				continue
			_hit[p] = true
			var result := p.receive_attack(self, 1, center())
			if result != Player.Defense.HIT:
				# 떨어지는 종은 막아도 밀려난다
				p.velocity.x = signf(p.global_position.x - _bell_top.x) * 160.0
	if _bell_top.y >= _floor_y - SPRITE_H:
		_land()


func _land() -> void:
	_set_state(State.DOWN)
	_make_sound("slam", 13.0, 1.0, 0.6, 0.0)
	Fx.shake(5.0)
	Fx.hitstop(0.05)
	var at := Vector2(_bell_top.x, _floor_y - 2.0)
	Fx.sparks(at + Vector2(-16, 0), SoundVision.COL_ENEMY, 8, Vector2(-1, -0.6), 100.0)
	Fx.sparks(at + Vector2(16, 0), SoundVision.COL_ENEMY, 8, Vector2(1, -0.6), 100.0)
	Fx.dust(at + Vector2(-14, 2), 9, -1.0)
	Fx.dust(at + Vector2(14, 2), 9, 1.0)


## 바닥에 내려앉은 동안만 칠 수 있다.
func _down() -> void:
	if _t >= (down_time if phase == 1 else down_time * 0.8):
		_set_state(State.RISE)
		Sfx.play_at("creak", _bell_top, -4.0, 0.8)


func _rise() -> void:
	var k := clampf(_t / rise_time, 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	var low := _floor_y - SPRITE_H
	_bell_top = Vector2(_pivot.x, lerpf(low, _hanging_top().y, ease_k))
	if _t >= rise_time:
		_set_state(State.IDLE)


## 울음 준비: 웅웅거림이 커진다.
func _charge(delta: float) -> void:
	_bell_top = _hanging_top() + Vector2(randf_range(-1.0, 1.0) * minf(_t, 1.0), 0.0).round()
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.25
		_reveal(0.4 + _t * 0.5, 0.5)
	if _t >= (charge_time if phase == 1 else charge_time * 0.8):
		_toll()


## 크게 운다: 온 종루가 하얗게 드러나고, 귀가 먹고, 바닥으로 충격이 퍼진다.
func _toll() -> void:
	_set_state(State.IDLE)
	Sfx.play_at("temple_bell", center(), 2.0)
	if SoundVision.current:
		SoundVision.current.big_sound(1.0, 2.0)
	_make_sound("", 20.0, 1.0, 0.0, 0.0)
	Fx.shake(6.0)
	var ring := ShockRing.new()
	ring.source = self
	ring.position = Vector2(_bell_top.x, _floor_y)
	ring.speed = 170.0 if phase == 1 else 200.0
	ring.max_radius = maxf(_bell_top.x - _left, _right - _bell_top.x)
	Stage.current.effects.add_child(ring)
	if phase == 2:
		_since_toll = 0


func _broken() -> void:
	# 떨어져 조용해졌다가 천천히 다시 매달린다
	if _t < 2.6:
		return
	var k := clampf((_t - 2.6) / 2.0, 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	_bell_top = Vector2(_pivot.x, lerpf(_floor_y - SPRITE_H, _hanging_top().y, ease_k))
	if k >= 1.0:
		_set_state(State.CLEANSED)


## 맑아진 종: 호박색으로 웅웅거리며 누가 쳐 주기를 기다린다.
func _cleansed(delta: float) -> void:
	_bell_top = _hanging_top()
	_hum -= delta
	if _hum <= 0.0:
		_hum = 2.2
		if SoundVision.current:
			SoundVision.current.emit(center(), SoundVision.Ch.ENV, 6.0, 0.8)
		_reveal(0.8, 1.4, SoundVision.COL_ENV)


# ---------------------------------------------------------------- 맞기

func is_hittable() -> bool:
	return state != State.SLEEP and state != State.BROKEN and state != State.RUNG


func hurt_rect() -> Rect2:
	return Rect2(_bell_top.x - BODY.x * 0.5, _bell_top.y + SPRITE_H - BODY.y, BODY.x, BODY.y)


func center() -> Vector2:
	return _bell_top + Vector2(0.0, SPRITE_H * 0.55)


## 아직 쓰러뜨리지 못했나 (남은 요괴 수에 하나로 들어간다)
func is_threat() -> bool:
	return state != State.BROKEN and state != State.CLEANSED and state != State.RUNG


func receive_hit(attacker: Player, dmg: int, kind: String) -> bool:
	var side := signf(attacker.global_position.x - center().x)
	var at := center() + Vector2(side * 14.0, 6.0)
	if state == State.CLEANSED:
		if Stage.current and Stage.current.remaining_enemies() > 0:
			# 요괴가 남아 있으면 종이 울리지 않고 둔하게 막힌다
			Sfx.play_at("clang_block", at, -8.0, 0.5)
			_reveal(0.5, 0.6, SoundVision.COL_ENV)
			return false
		_ring_last(attacker)
		return true
	if state != State.DOWN:
		# 매달린 종은 칼이 튕겨 나온다
		Sfx.play_at("clang_block", at, -4.0, 0.7)
		Fx.sparks(at, SoundVision.COL_FLASH, 4, Vector2(side, -0.5), 70.0)
		Fx.flash(at, SoundVision.COL_FLASH, 5.0)
		_reveal(0.6, 0.7)
		return false
	hp -= dmg
	_eye_shut = 0.35
	Sfx.play_at("temple_bell", at, -14.0, 1.7)
	_make_sound("clang_kill", 10.0, 1.0, 0.0, -6.0)
	Fx.hitstop(0.07 if kind != "iaido" else 0.1)
	Fx.shake(2.0)
	Fx.sparks(at, SoundVision.COL_ENEMY, 10, Vector2(side, -0.4), 100.0)
	Fx.flash(at, SoundVision.COL_ENEMY, 9.0)
	if hp <= 0:
		_defeat()
	elif phase == 1 and hp * 2 <= max_hp:
		phase = 2
		_summon_cd = 0.0
	return true


func _defeat() -> void:
	_set_state(State.BROKEN)
	_bell_top = Vector2(_pivot.x, _floor_y - SPRITE_H)
	Sfx.play_at("yokai_hiss", center(), 4.0, 0.6)
	Sfx.play_at("slam", center(), 0.0, 0.8)
	if SoundVision.current:
		SoundVision.current.big_sound(0.8, 1.2)
	Fx.hitstop(0.25)
	Fx.shake(7.0)
	Fx.flash(center(), SoundVision.COL_FLASH, 16.0, true)
	# 불려 온 흉내 요괴도 흩어진다
	for m in _summoned:
		if is_instance_valid(m) and m.state != Enemy.State.DEAD:
			m.reveal(1.0, 1.6, SoundVision.COL_PURIFY)
			Fx.sparks(m.center(), SoundVision.COL_PURIFY, 10, Vector2.ZERO, 60.0)
			m.queue_free()
	_summoned.clear()


## 마지막 종소리: 산 전체가 호박빛으로 드러나고, 그 울림이 다 가라앉으면 끝 화면으로.
func _ring_last(_by: Player) -> void:
	_set_state(State.RUNG)
	Sfx.play("temple_bell", 3.0, 1.0, "SFX")
	var vision := SoundVision.current
	if vision:
		vision.set_fade_time(6.0)
		vision.emit(center(), SoundVision.Ch.ENV, 90.0, 1.3)
		vision.flash = 0.6
	Fx.shake(3.0)
	for p in Stage.current.players:
		p.control_lock = 999.0
		p.cancel_actions()


## 종소리가 산 아래로 다 내려갈 때까지 기다렸다가 어두워진다.
func _rung() -> void:
	if _t >= LAST_BELL_HOLD and not Stage.current.is_leaving():
		Stage.current.finish_with_fade()


# ---------------------------------------------------------------- 듣기, 부르기

func listen_cells() -> Array:
	var map := Stage.current.map
	return [map.cell_of(center()), map.cell_of(center() + Vector2(0.0, 18.0))]


## 사람 소리가 종에 닿으면 그 자리를 기억한다.
func on_wave(wave: SoundWave, _strength: float) -> void:
	if wave.channel != SoundVision.Ch.P1 and wave.channel != SoundVision.Ch.P2:
		return
	if state == State.SLEEP or wave.hear <= 0.0:
		return
	_target = wave.origin_px
	_heard_at = Time.get_ticks_msec() * 0.001


## 한동안 아무 소리도 못 들었으면 가장 가까운 사람의 기척을 쫓는다.
func _refresh_target() -> void:
	if Time.get_ticks_msec() * 0.001 - _heard_at > 3.0:
		_target = _nearest_player_pos()


func _nearest_player_pos() -> Vector2:
	var best := _target
	var best_d := INF
	for p in _players():
		var d := absf(p.global_position.x - _pivot.x)
		if d < best_d:
			best_d = d
			best = p.global_position
	return best


func _summon() -> void:
	_make_sound("yokai_hiss", 10.0, 0.9, 0.0, -2.0)
	for x in [_left + 40.0, _right - 40.0]:
		var m: Enemy = MIMIC.instantiate()
		m.spawn_id = -1
		m.max_hp = 2   # 불려 온 것은 맵의 흉내 요괴보다 약하다
		m.position = Vector2(x, _floor_y)
		m.facing = 1 if x < _pivot.x else -1
		Stage.current.entities.add_child(m)
		m.reveal(0.9, 1.2)
		_summoned.append(m)


func _alive_summons() -> int:
	var n := 0
	for m in _summoned:
		if is_instance_valid(m) and m.state != Enemy.State.DEAD:
			n += 1
	return n


## 2P 가 싸움 도중 들어오면 체력이 조금 는다.
func _update_coop() -> void:
	var now_coop := Stage.current.players.size() > 1
	if now_coop and not _coop and state != State.SLEEP and hp > 0:
		max_hp += coop_bonus_hp
		hp += coop_bonus_hp
	_coop = now_coop


## 모두 쓰러져 장승에서 다시 시작하면 종도 처음으로
func _reset() -> void:
	if state == State.CLEANSED or state == State.RUNG or state == State.BROKEN:
		return
	for m in _summoned:
		if is_instance_valid(m):
			m.queue_free()
	_summoned.clear()
	_pivot.x = _home_x
	_angle = 0.0
	hp = max_hp
	phase = 1
	_set_state(State.SLEEP)
	_bell_top = _hanging_top()


# ---------------------------------------------------------------- 도우미

func _players() -> Array[Player]:
	var out: Array[Player] = []
	for p in Stage.current.players:
		if is_instance_valid(p) and not p.downed:
			out.append(p)
	return out


func _in_arena(pos: Vector2) -> bool:
	return pos.x > _left and pos.x < _right and pos.y > _pivot.y and pos.y <= _floor_y + 2.0


func _make_sound(sound: String, radius: float, power: float, hear := 0.0, db := 0.0) -> void:
	if SoundVision.current:
		SoundVision.current.emit(center(), SoundVision.Ch.ENEMY, radius, power, hear, self)
	if sound != "":
		Sfx.play_at(sound, center(), db, randf_range(0.95, 1.05))
	_reveal(clampf(power, 0.3, 1.0), 1.1)


func _reveal(strength: float, life := 1.1, col := SoundVision.COL_ENEMY) -> void:
	if SoundVision.current == null:
		return
	var c := col
	c.a = strength
	SoundVision.current.ghosts.snapshot(_body, c, life)
