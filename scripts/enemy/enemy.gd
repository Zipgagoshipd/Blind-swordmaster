@abstract
class_name Enemy
extends CharacterBody2D
## 적 공통. 소리를 듣고 움직인다: 평온 → 의심(살피러 감) → 추격.
## 공격 0.4초 전에는 반드시 칼 뽑는 소리를 낸다. 그때 막기를 누르면 패링.
## 적의 몸은 보이지 않는다. 소리를 낸 순간(또는 내 소리가 닿은 순간)의 모습만 잔상으로 남는다.
## 한 대에 쓰러지지 않는다:
##   눈치채지 못한 적의 등 뒤를 베면 세 배로 아프고 놀라 비틀거린다 (그 사이 쓰러뜨리면 소리 없이 끝난다)
##   받아쳐서 비틀거리는 동안에는 두 배로 아프다
##   연달아 맞으면 몇 대까지만 움찔하고, 그다음엔 맞으면서도 곧바로 반격한다

enum State { CALM, SUSPICIOUS, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, HURT, DEAD }

const BACKSTAB_MULT := 3      ## 몰래 등 뒤를 베면
const STAGGER_MULT := 2       ## 비틀거리는 적을 베면
const BACKSTAB_STUN := 1.2    ## 몰래 베인 적이 놀라 비틀거리는 시간
const COMBO_RESET := 1.1      ## 이만큼 안 맞으면 연달아 맞은 수를 잊는다

@export_group("몸")
@export var max_hp := 6
@export var body_size := Vector2(14, 24)   ## 맞는 범위
@export var gravity := 900.0
@export var flinch_limit := 2              ## 연달아 이만큼 맞으면 더는 움찔하지 않고 곧바로 반격한다
@export var armored_attack := false        ## 공격 준비와 공격 중에는 맞아도 멈추지 않는다 (덩치 큰 적)

@export_group("걸음")
@export var walk_speed := 34.0
@export var chase_speed := 78.0
@export var patrol_range := 40.0           ## 처음 자리에서 좌우로 오가는 거리 (0이면 제자리)
@export var step_stride := 24.0
@export var step_radius := 4.0
@export var step_power := 0.7
@export var step_sound := "enemy_step"
@export var step_db := -6.0
@export var max_climb := 2                 ## 쫓을 때 뛰어오르는 높이 (칸)
@export var max_drop := 3                  ## 쫓을 때 뛰어내리는 높이 (칸)

@export_group("듣기")
@export var notice_level := 0.12           ## 이만큼 들리면 살피러 간다
@export var alert_level := 0.5             ## 이만큼 들리면 쫓아온다
@export var react_delay := 0.28            ## 듣고 돌아보기까지 (이 사이에는 암살 가능)
@export var sense_range := 18.0            ## 앞에 이만큼 가까이 오면 소리 없이도 눈치챈다
@export var track_range := 56.0            ## 쫓는 중 이 안의 상대는 숨소리로 따라간다
@export var alert_sound := "grunt"         ## 눈치챘을 때 내는 소리 ("" 이면 소리 없이)

@export_group("공격")
@export var attack_range := 26.0
@export var attack_reach := 30.0
@export var damage := 1
@export var windup_time := 0.4             ## 칼 뽑는 소리부터 공격까지 (모든 적이 같은 규칙)
@export var strike_time := 0.14
@export var recover_time := 0.55
@export var attack_cooldown := 1.0
@export var lunge_speed := 70.0
@export var draw_sound := "sword_draw"
@export var swing_sound := "slash"

var state := State.CALM
var hp := 6
var facing := -1
var home := Vector2.ZERO
var target := Vector2.ZERO                 ## 가려는 곳 (마지막으로 소리가 들린 곳)
var target_player: Player
var spawn_id := -1                         ## 스테이지가 매기는 번호 (죽은 적 기억용)

var _state_time := 0.0
var _cooldown := 0.0
var _pause := 0.0
var _patrol_dir := -1
var _on_post := true          ## 제자리 보초가 제자리에서 처음 방향을 보고 있나
var _blocked := false
var _lost := 0.0
var _look_turn := 0.0
var _stagger_len := 1.6
var _strike_hits := {}
var _step_dist := 0.0
var _prev_x := 0.0
var _react := 0.0
var _pending_pos := Vector2.ZERO
var _pending_alert := false
var _pending_src: Object
var _corpse_time := 0.0
var _corpse_shown := false
var _combo := 0               ## 연달아 맞은 수
var _combo_left := 0.0
var _counter_armor := false   ## 연달아 맞다가 시작한 반격은 끊기지 않는다
var _ambushed := false        ## 몰래 베여 놀란 채 비틀거리는 중

@onready var sprite: Sprite2D = $Sprite
var anim: SheetAnimator


func _ready() -> void:
	hp = max_hp
	home = global_position
	target = global_position
	_prev_x = global_position.x
	_patrol_dir = facing
	anim = SheetAnimator.new(sprite, animation_table())
	anim.play("idle")
	sprite.visible = false
	add_to_group("enemies")
	if SoundVision.current:
		SoundVision.current.add_listener(self)


func _exit_tree() -> void:
	if SoundVision.current:
		SoundVision.current.remove_listener(self)


# ---------------------------------------------------------------- 자식이 채우는 것

## 상태와 상관없이 늘 하는 일 (숨소리, 흉내 소리, 북 치기 등)
@abstract func ambient_tick(delta: float) -> void


## 행 번호는 tools/gen_enemies.py 와 같아야 한다.
func animation_table() -> Dictionary:
	return {
		"idle": {"row": 0, "frames": 6, "fps": 6.0, "loop": true},
		"walk": {"row": 1, "frames": 8, "fps": 10.0, "loop": true},
		"run": {"row": 2, "frames": 8, "fps": 14.0, "loop": true},
		"windup": {"row": 3, "frames": 4, "fps": 10.0, "loop": false},
		"attack": {"row": 4, "frames": 5, "fps": 20.0, "loop": false},
		"stagger": {"row": 5, "frames": 4, "fps": 8.0, "loop": true},
		"hurt": {"row": 6, "frames": 2, "fps": 8.0, "loop": false},
		"die": {"row": 7, "frames": 5, "fps": 9.0, "loop": false},
	}


## 공격이 닿는 범위. 북 요괴처럼 사방을 치는 적은 덮어쓴다.
func strike_rect() -> Rect2:
	var x0 := global_position.x if facing > 0 else global_position.x - attack_reach
	return Rect2(x0, global_position.y - 24.0, attack_reach, 24.0)


## 칼을 휘두르는 순간. 북 요괴는 북을 친다.
func on_strike_start() -> void:
	make_sound(swing_sound, 3.5, 0.9, 0.0, -4.0)


func is_hittable() -> bool:
	return state != State.DEAD


func is_aware() -> bool:
	return state != State.CALM and state != State.SUSPICIOUS


func hurt_rect() -> Rect2:
	return Rect2(global_position.x - body_size.x * 0.5, global_position.y - body_size.y, body_size.x, body_size.y)


func center() -> Vector2:
	return global_position + Vector2(0.0, -body_size.y * 0.5)


# ---------------------------------------------------------------- 매 프레임

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		_dead_process(delta)
		return
	if _fell_out():
		return
	_state_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_combo_left -= delta
	if _combo_left <= 0.0:
		_combo = 0
	_tick_reaction(delta)
	ambient_tick(delta)
	_sense_players()
	match state:
		State.CALM:
			_calm(delta)
		State.SUSPICIOUS:
			_suspicious(delta)
		State.CHASE:
			_chase(delta)
		State.WINDUP:
			_halt(delta)
			if _state_time >= windup_time:
				_start_strike()
		State.STRIKE:
			_strike(delta)
		State.RECOVER:
			_halt(delta)
			if _state_time >= recover_time:
				_set_state(State.CHASE)
		State.STAGGER:
			_halt(delta)
			if _state_time >= _stagger_len:
				_ambushed = false
				_set_state(State.CHASE)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
			if _state_time >= 0.3:
				_set_state(State.CHASE)
	velocity.y = minf(velocity.y + gravity * delta, 420.0)
	move_and_slide()
	_footsteps()
	_pick_animation()
	anim.update(delta)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0
	_lost = 0.0
	_look_turn = 0.0


func _halt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)


# ---------------------------------------------------------------- 움직임

## 평온: 정해진 범위를 오가며 끝에서 잠깐 쉰다.
func _calm(delta: float) -> void:
	if patrol_range <= 0.0:
		_stand_guard(delta)
		return
	if _pause > 0.0:
		_pause -= delta
		_halt(delta)
		return
	var goal := home.x + _patrol_dir * patrol_range
	var arrived := _walk_toward(goal, walk_speed, delta, false)
	if arrived or _blocked:
		_patrol_dir = -_patrol_dir
		_pause = randf_range(1.0, 2.4)


## 제자리 보초: 자리를 떴으면 돌아가서 처음 보던 쪽을 본다.
func _stand_guard(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		_halt(delta)
	elif absf(global_position.x - home.x) > 4.0 and not _blocked:
		_walk_toward(home.x, walk_speed, delta, false)
		_on_post = false
	else:
		_halt(delta)
		if not _on_post:
			_on_post = true
			facing = _patrol_dir


## 의심: 소리 난 곳으로 걸어가서 두리번거리다가 돌아간다.
func _suspicious(delta: float) -> void:
	var arrived := _walk_toward(target.x, walk_speed * 1.25, delta, true)
	if arrived or _blocked:
		_look_turn += delta
		if _look_turn > 0.75:
			_look_turn = 0.0
			facing = -facing
		_lost += delta
		if _lost > 2.4:
			target = home
			_set_state(State.CALM)
			_pause = 0.5


## 추격: 마지막으로 들린 곳으로 달려간다. 가까우면 숨소리로 따라가서 벤다.
func _chase(delta: float) -> void:
	var p := _tracked_player()
	if p:
		target = p.global_position
		target_player = p
		if _in_attack_range(p) and _cooldown <= 0.0:
			facing = 1 if p.global_position.x > global_position.x else -1
			_start_windup()
			return
	var arrived := _walk_toward(target.x, chase_speed, delta, true)
	if p and absf(p.global_position.x - global_position.x) < attack_range:
		arrived = true
	if arrived or _blocked:
		_lost += delta
		if _lost > 1.6:
			_set_state(State.SUSPICIOUS)
	else:
		_lost = 0.0


## x 로 걸어간다. 도착하면 true. 낭떠러지나 벽에 막히면 _blocked.
func _walk_toward(x: float, speed: float, delta: float, bold: bool) -> bool:
	_blocked = false
	var dx := x - global_position.x
	if absf(dx) < 4.0:
		_halt(delta)
		return true
	var dir := 1 if dx > 0.0 else -1
	facing = dir
	if is_on_floor():
		var drop := _drop_ahead(dir)
		var wall := _wall_ahead(dir)
		if wall > 0:
			if bold and wall <= max_climb and _head_clear(wall):
				velocity.y = -sqrt(2.0 * gravity * (wall * LevelMap.TILE + 6.0))
			else:
				_blocked = true
		elif drop > 0 and (not bold or drop > max_drop):
			_blocked = true
	if _blocked:
		_halt(delta)
		return false
	velocity.x = move_toward(velocity.x, dir * speed, 600.0 * delta)
	return false


## 앞 발밑이 몇 칸 꺼져 있나 (0이면 평지, 99면 바닥이 안 보임)
func _drop_ahead(dir: int) -> int:
	var map := _map()
	if map == null:
		return 0
	var probe := global_position + Vector2(dir * (body_size.x * 0.5 + 3.0), -2.0)
	var c := map.cell_of(probe)
	for d in 6:
		var y := c.y + 1 + d
		if map.is_solid(c.x, y) or map.is_oneway(c.x, y):
			return d
	return 99


## 바로 앞 벽 높이 (칸). 0이면 벽 없음.
func _wall_ahead(dir: int) -> int:
	var map := _map()
	if map == null:
		return 0
	var probe := global_position + Vector2(dir * (body_size.x * 0.5 + 2.0), -2.0)
	var c := map.cell_of(probe)
	var h := 0
	while h < 5 and map.is_solid(c.x, c.y - h):
		h += 1
	return h


func _head_clear(rise: int) -> bool:
	var map := _map()
	if map == null:
		return true
	var c := map.cell_of(global_position + Vector2(0.0, -2.0))
	for k in range(1, rise + 3):
		if map.is_solid(c.x, c.y - k):
			return false
	return true


func _map() -> LevelMap:
	return Stage.current.map if Stage.current else null


func _footsteps() -> void:
	if step_radius <= 0.0:
		return
	if is_on_floor() and absf(velocity.x) > 5.0:
		_step_dist += absf(global_position.x - _prev_x)
		var running := absf(velocity.x) > walk_speed * 1.4
		var stride := step_stride * (1.25 if running else 1.0)
		if _step_dist >= stride:
			_step_dist = 0.0
			var mask := SoundVision.current.masking if SoundVision.current else 0.0
			var r := step_radius * (1.35 if running else 1.0) * (1.0 - 0.65 * mask)
			make_sound(step_sound, r, step_power, 0.0, step_db - 6.0 * mask)
	_prev_x = global_position.x


# ---------------------------------------------------------------- 듣기

func listen_cells() -> Array[Vector2i]:
	var map := _map()
	if map == null:
		return []
	return [map.cell_of(global_position + Vector2(0.0, -6.0)), map.cell_of(global_position + Vector2(0.0, -body_size.y + 4.0))]


func on_wave(wave: SoundWave, strength: float) -> void:
	if state == State.DEAD:
		return
	var from_player := wave.channel == SoundVision.Ch.P1 or wave.channel == SoundVision.Ch.P2
	if not from_player:
		return
	# 내 소리가 닿으면 메아리처럼 모습이 드러난다
	var life := 1.4 if wave.reveals_hidden else 0.8
	reveal(clampf(0.3 + strength, 0.0, 1.0), life)
	if wave.hear > 0.0:
		hear(wave.origin_px, wave.hear * strength, wave.source)


## 큰 소리(천둥, 북, 대왕 요괴의 호령)가 나면 화면 안의 적이 하얗게 드러난다.
func on_flash(strength: float) -> void:
	if state == State.DEAD:
		return
	reveal(clampf(strength, 0.3, 1.0), 1.0, SoundVision.COL_FLASH)


## 소리를 들었다. 크기에 따라 살피러 가거나 쫓아온다. 바로 돌아보지는 않는다.
func hear(pos: Vector2, loudness: float, src: Object) -> void:
	if loudness < notice_level:
		return
	var alert := loudness >= alert_level
	match state:
		State.CALM, State.SUSPICIOUS:
			if _react > 0.0 and (_pending_alert or not alert):
				_pending_pos = pos
				return
			_react = react_delay
			_pending_pos = pos
			_pending_alert = alert
			_pending_src = src
		State.CHASE:
			target = pos
			if src is Player:
				target_player = src
		_:
			target = pos


func _tick_reaction(delta: float) -> void:
	if _react <= 0.0:
		return
	_react -= delta
	if _react > 0.0 or (state != State.CALM and state != State.SUSPICIOUS):
		return
	if _pending_alert:
		_alert(_pending_pos, _pending_src)
	else:
		target = _pending_pos
		facing = 1 if target.x > global_position.x else -1
		_set_state(State.SUSPICIOUS)


func _alert(pos: Vector2, src: Object) -> void:
	target = pos
	if src is Player:
		target_player = src
	facing = 1 if pos.x > global_position.x else -1
	_set_state(State.CHASE)
	_react = 0.0
	if alert_sound != "":
		make_sound(alert_sound, 3.0, 0.85, 0.0, -5.0)


## 소리 없이도 눈치채는 경우: 바로 앞에 있거나, 몰래 걷지 않고 바짝 붙었을 때
func _sense_players() -> void:
	if state != State.CALM and state != State.SUSPICIOUS:
		return
	for p in _players():
		var d := p.global_position - global_position
		if absf(d.y) > 24.0:
			continue
		var in_front := signf(d.x) == float(facing) and absf(d.x) < sense_range
		var bumped := absf(d.x) < 10.0 and not p.is_sneaking()
		if in_front or bumped:
			_alert(p.global_position, p)
			return


## 쫓는 중 가까이 있는 상대 (숨소리, 옷자락 소리로 안다)
func _tracked_player() -> Player:
	var best: Player = null
	var best_d := track_range
	for p in _players():
		var d := p.global_position - global_position
		if absf(d.y) > 40.0:
			continue
		if absf(d.x) < best_d:
			best_d = absf(d.x)
			best = p
	return best


func _in_attack_range(p: Player) -> bool:
	var d := p.global_position - global_position
	return absf(d.x) <= attack_range and absf(d.y) < 22.0


func _players() -> Array[Player]:
	var out: Array[Player] = []
	if Stage.current:
		for p in Stage.current.players:
			if is_instance_valid(p) and not p.downed:
				out.append(p)
	return out


# ---------------------------------------------------------------- 공격

func _start_windup() -> void:
	_set_state(State.WINDUP)
	velocity.x = 0.0
	anim.play("windup", true)
	# 규칙: 공격 0.4초 전 반드시 칼 뽑는 소리. 패링 타이밍의 신호다.
	make_sound(draw_sound, 7.0, 1.0, 0.0, -1.0)


func _start_strike() -> void:
	_set_state(State.STRIKE)
	_strike_hits.clear()
	velocity.x = facing * lunge_speed
	anim.play("attack", true)
	on_strike_start()


func _strike(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
	if _strike_players(strike_rect()):
		return
	if _state_time >= strike_time:
		_end_attack()


## 공격 범위 안의 사람을 친다. 막히거나 받아쳐져서 공격이 끝났으면 true.
func _strike_players(rect: Rect2) -> bool:
	for p in _players():
		if _strike_hits.has(p) or not rect.intersects(p.hurt_rect()):
			continue
		_strike_hits[p] = true
		match p.receive_attack(self, damage, center()):
			Player.Defense.PARRIED:
				stagger(p.parry_stun)
				return true
			Player.Defense.BLOCKED:
				velocity.x = -facing * 90.0
				_end_attack()
				return true
	return false


func _end_attack() -> void:
	_cooldown = attack_cooldown
	_counter_armor = false
	_set_state(State.RECOVER)


## 패링당하거나 몰래 베여 비틀거린다. 그동안 맞으면 더 아프다.
func stagger(seconds: float) -> void:
	_stagger_len = seconds
	_counter_armor = false
	_combo = 0
	_set_state(State.STAGGER)
	velocity.x = -facing * 70.0
	anim.play("stagger", true)
	make_sound("grunt", 3.0, 0.9, 0.0, -4.0)


## 플레이어의 칼에 닿았다. 맞았으면 true.
func receive_hit(attacker: Player, dmg: int, kind: String) -> bool:
	if not is_hittable():
		return false
	var side := signf(attacker.global_position.x - global_position.x)
	var backstab := not is_aware() and side != 0.0 and int(side) != facing
	var staggered := state == State.STAGGER
	if backstab:
		dmg *= BACKSTAB_MULT
		_ambushed = true
		Game.on_backstab()
	elif staggered:
		dmg *= STAGGER_MULT
	hp -= dmg
	target = attacker.global_position
	target_player = attacker
	if hp <= 0:
		die(attacker, _ambushed)
		return true
	_hit_feedback(side, backstab or staggered)
	if backstab:
		facing = int(side)
		stagger(BACKSTAB_STUN)
		return true
	if staggered:
		return true   # 비틀거리는 동안은 움찔하지 않고 계속 맞는다
	_combo += 1
	_combo_left = COMBO_RESET
	if (armored_attack or _counter_armor) and (state == State.WINDUP or state == State.STRIKE):
		return true   # 하던 공격을 멈추지 않는다
	if side != 0.0:
		facing = int(side)
	if _combo >= flinch_limit:
		# 더는 움찔하지 않는다: 맞으면서 곧바로 반격 (규칙대로 칼 뽑는 소리부터)
		_combo = 0
		_counter_armor = true
		_start_windup()
		return true
	on_flinch(side, kind)
	return true


## 움찔하며 밀려난다. 날거나 매달린 적은 덮어쓴다.
func on_flinch(side: float, kind: String) -> void:
	var knock := 170.0 if kind == "fan" else 110.0   # 무녀의 부채는 더 멀리 민다
	_set_state(State.HURT)
	velocity = Vector2(-side * knock, -60.0)
	anim.play("hurt", true)


## 맞은 소리와 불꽃. 몰래 베여 놀란 동안에는 소리가 작다.
func _hit_feedback(side: float, heavy: bool) -> void:
	var at := center() + Vector2(side * 4.0, 0.0)
	if _ambushed:
		make_sound("hit_flesh", 2.5, 0.7, 0.0, -12.0)
	else:
		make_sound("hit_flesh", 5.0, 0.9, 0.0, -3.0)
	var col := SoundVision.COL_FLASH if heavy else SoundVision.COL_ENEMY
	Fx.hitstop(0.08 if heavy else 0.06)
	Fx.shake(2.5 if heavy else 1.5)
	Fx.sparks(at, col, 12 if heavy else 8, Vector2(-side, -0.4), 110.0 if heavy else 90.0)
	Fx.flash(at, col, 8.0 if heavy else 6.0)


## 쓰러진다. quiet 면 (몰래 베여 놀란 채로) 소리 없이.
func die(killer: Player, quiet: bool) -> void:
	var at := center()
	_set_state(State.DEAD)
	remove_from_group("enemies")
	collision_layer = 0
	velocity.x = signf(global_position.x - killer.global_position.x) * 60.0
	anim.play("die", true)
	if quiet:
		# 소리 없는 암살: 가까운 곳만 살짝
		make_sound("hit_flesh", 2.5, 0.7, 0.0, -12.0)
		Fx.hitstop(0.06)
		Fx.sparks(at, SoundVision.COL_ENEMY, 5, Vector2.ZERO, 50.0)
		Fx.flash(at, SoundVision.COL_ENEMY, 4.0)
	else:
		# 쨍: 넓게 드러난다
		killer.make_noise(14.0, 1.0, 0.6, "clang_kill", 0.0, true, at)
		Sfx.play_at("enemy_die", at, -4.0)
		Fx.hitstop(0.09)
		Fx.shake(3.0)
		Fx.sparks(at, SoundVision.COL_FLASH, 14, Vector2.ZERO, 120.0)
		Fx.flash(at, SoundVision.COL_FLASH, 11.0)
	reveal(1.0, 1.8)
	if Stage.current:
		Stage.current.on_enemy_killed(self)


func _dead_process(delta: float) -> void:
	_corpse_time += delta
	velocity.x = move_toward(velocity.x, 0.0, 200.0 * delta)
	velocity.y = minf(velocity.y + gravity * delta, 420.0)
	move_and_slide()
	anim.update(delta)
	# 쓰러져 땅에 닿는 소리
	if not _corpse_shown and _corpse_time > 0.45:
		_corpse_shown = true
		make_sound("land", 3.0, 0.6, 0.0, -8.0, false)
		reveal(0.8, 2.2)
	if _corpse_time > 3.0:
		queue_free()


## 밀려서 낭떠러지 밑으로 떨어지면 그대로 사라진다 (쓰러뜨린 것으로 친다)
func _fell_out() -> bool:
	var map := _map()
	if map == null or global_position.y < map.pixel_size().y + 48.0:
		return false
	_set_state(State.DEAD)
	remove_from_group("enemies")
	collision_layer = 0
	if Stage.current:
		Stage.current.on_enemy_killed(self)
	queue_free()
	return true


## 다시 시작할 때 살아 있는 적은 제자리로
func reset_to_home() -> void:
	global_position = home
	velocity = Vector2.ZERO
	hp = max_hp
	facing = _patrol_dir
	target = home
	target_player = null
	_react = 0.0
	_cooldown = 0.0
	_combo = 0
	_counter_armor = false
	_ambushed = false
	_set_state(State.CALM)


# ---------------------------------------------------------------- 소리와 잔상

## 적이 내는 소리. 주홍 음파 + 실제 소리 + 그 순간의 잔상.
func make_sound(sound: String, radius: float, power: float, hear_level := 0.0, db := 0.0, ghost := true) -> void:
	var at := center()
	if SoundVision.current:
		SoundVision.current.emit(at, SoundVision.Ch.ENEMY, radius, power, hear_level, self)
	if sound != "":
		Sfx.play_at(sound, at, db, randf_range(0.94, 1.06))
	if ghost:
		reveal(clampf(power, 0.3, 1.0), 1.1)


## 지금 모습을 잔상으로 남긴다 (적은 이것으로만 보인다).
func reveal(strength: float, life := 1.1, col := SoundVision.COL_ENEMY) -> void:
	if SoundVision.current == null:
		return
	sprite.flip_h = facing < 0
	var c := col
	c.a = strength
	SoundVision.current.ghosts.snapshot(sprite, c, life)


func _pick_animation() -> void:
	sprite.flip_h = facing < 0
	match state:
		State.WINDUP, State.STRIKE, State.STAGGER, State.HURT, State.DEAD:
			return
		State.RECOVER:
			anim.play("idle")
		_:
			if absf(velocity.x) > walk_speed * 1.3:
				anim.play("run")
			elif absf(velocity.x) > 4.0:
				anim.play("walk")
			else:
				anim.play("idle")
