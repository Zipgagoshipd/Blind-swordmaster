class_name DaewangBoss
extends Enemy
## 대왕 요괴. 마지막 마당 마을 뜰에서 기다린다. 투구와 갑옷 차림의 큰 몸에 긴 칼을 든 모습으로 들린다.
## 다른 적처럼 보이지 않고, 갑옷 발소리와 공격 소리, 내 소리가 닿은 순간에만 드러난다.
## 뜰에 들어서면 크게 호령하고 호위 요괴 둘을 부른다. 모든 공격 앞에는 0.4초 넘게 칼 뽑는 소리가 난다.
##   휘두르기: 가까우면 칼을 어깨 뒤로 젖혔다가 앞을 크게 가른다 (때맞춰 막으면 크게 비틀거린다)
##   돌진: 낮게 웅크렸다가 몸을 던져 찌르며 달려온다 (뛰어넘거나 막는다)
##   내려찍기: 뛰어올라 사람이 선 자리로 떨어진다. 떨어진 자리에서 땅울림이 양옆으로 퍼진다
##   화살비: 칼끝을 하늘로 세우면 화살이 바람 소리를 내며 떨어진다 (소리 나는 자리를 피한다)
##   호위 부르기: 처음, 체력이 절반 아래로 내려갈 때, 그 뒤로는 호위가 모자랄 때마다
## 체력이 절반 아래면 더 빠르고, 휘두르기를 두 번 잇고, 내려찍은 뒤 곧바로 베고, 화살이 더 많이 떨어진다.
## 쓰러뜨리면 몸속 정수가 호박빛으로 드러난다 (scripts/boss/essence.gd).

enum Act { SLEEP, SUMMON, CHASE, SWEEP_WIND, SWEEP, DASH_WIND, DASH, LEAP_WIND, LEAP, SLAM, VOLLEY, RECOVER, STAGGER, DEAD }
enum Move { SWEEP, DASH, LEAP, VOLLEY }

const GUARD := preload("res://scenes/enemy/royal_guard.tscn")
const ARENA_HEIGHT := 5        ## 위로 이만큼(칸) 트인 곳만 뜰로 친다 (낮은 문간에서 멈춘다)
const MIN_WIND := 0.45         ## 칼 뽑는 소리부터 공격까지 가장 짧은 시간 (규칙은 0.4초)
const GLINT_BEFORE := 0.2      ## 공격 직전 칼날이 번쩍이는 때
const STAGGER_TIME := 1.7      ## 받아쳐진 뒤 비틀거리는 시간 (그동안 두 배로 아프다)
const CORPSE_DELAY := 2.2      ## 쓰러진 뒤 정수가 드러나기까지
const FLINCH_TIME := 0.25      ## 걷거나 쉬다가 맞으면 잠깐 움찔한다 (공격은 끊기지 않는다)

@export_group("대왕 요괴")
@export var base_hp := 36
@export var coop_bonus_hp := 14
@export var guard_hp := 4                ## 불려 온 호위는 마당의 호위보다 약하다
@export var summon_every := 16.0         ## 둘째 국면에서 호위가 모자라면 다시 부르는 간격
@export var sweep_wind := 0.6
@export var dash_wind := 0.65
@export var leap_wind := 0.5
@export var dash_speed := 300.0
@export var leap_time := 0.75
@export var volley_count := 5

var act := Act.SLEEP
var phase := 1
var arena_left := 0.0
var arena_right := 0.0
var floor_y := 0.0
var essence: Essence

var _t := 0.0                  ## 지금 동작이 된 뒤 지난 시간
var _len := 0.0                ## 지금 동작의 길이
var _glinted := false
var _hits := {}
var _move_cd := 0.0            ## 다음 공격을 고르기까지
var _last_move := -1
var _second_sweep := false     ## 둘째 국면: 지금 휘두르기가 이어 베는 두 번째인가
var _follow_up := false        ## 둘째 국면: 내려찍은 뒤 곧바로 벤다
var _phase_roar := false       ## 둘째 국면으로 넘어가며 호령할 차례
var _summon_cd := 0.0
var _to_call := 0
var _fired := false
var _guards: Array[Enemy] = []
var _arrows: Array[RoyalArrow] = []
var _coop := false
var _trail := 0.0
var _flinch := 0.0
var _creak := 3.0
var _bar := 1.0                ## HUD 체력 막대 (맞으면 천천히 따라 줄어든다)
var _dead_t := 0.0
var _home_facing := -1


func _ready() -> void:
	super()
	spawn_id = -1
	_measure_arena()
	_home_facing = -1 if global_position.x > (arena_left + arena_right) * 0.5 else 1
	facing = _home_facing
	max_hp = base_hp
	hp = max_hp
	if Stage.current:
		Stage.current.respawned.connect(_reset)


## 행 번호는 tools/gen_royal.py 의 BOSS_ROWS 와 같아야 한다. 준비 동작의 마지막 칸이 칼날이 번쩍이는 칸.
func animation_table() -> Dictionary:
	return {
		"idle": {"row": 0, "frames": 6, "fps": 5.0, "loop": true},
		"walk": {"row": 1, "frames": 8, "fps": 8.0, "loop": true},
		"sweep_wind": {"row": 2, "frames": 4, "fps": 12.0, "loop": false},
		"sweep": {"row": 2, "start": 4, "frames": 4, "fps": 16.0, "loop": false},
		"dash_wind": {"row": 3, "frames": 3, "fps": 8.0, "loop": false},
		"dash": {"row": 3, "start": 3, "frames": 2, "fps": 12.0, "loop": true},
		"dash_end": {"row": 3, "start": 5, "frames": 3, "fps": 6.0, "loop": false},
		"leap_wind": {"row": 4, "frames": 2, "fps": 6.0, "loop": false},
		"leap_rise": {"row": 4, "start": 2, "frames": 2, "fps": 8.0, "loop": false},
		"leap_fall": {"row": 4, "start": 4, "frames": 1, "fps": 1.0, "loop": false},
		"slam": {"row": 4, "start": 5, "frames": 3, "fps": 8.0, "loop": false},
		"summon": {"row": 5, "frames": 6, "fps": 7.0, "loop": false},
		"volley": {"row": 6, "frames": 6, "fps": 8.0, "loop": false},
		"stagger": {"row": 7, "frames": 4, "fps": 7.0, "loop": true},
		"hurt": {"row": 8, "frames": 2, "fps": 8.0, "loop": false},
		"die": {"row": 9, "frames": 6, "fps": 6.0, "loop": false},
	}


## 뜰의 바닥 높이와 양쪽 끝을 맵에서 잰다.
func _measure_arena() -> void:
	var map := _map()
	var c := map.cell_of(global_position + Vector2(0.0, -2.0))
	floor_y = (c.y + 1) * LevelMap.TILE
	var x := c.x
	while _open_column(map, x - 1, c.y):
		x -= 1
	arena_left = x * LevelMap.TILE
	x = c.x
	while _open_column(map, x + 1, c.y):
		x += 1
	arena_right = (x + 1) * LevelMap.TILE


## 바닥이 있고 위로 트인 칸인가 (발판은 막지 않는다)
func _open_column(map: LevelMap, x: int, row: int) -> bool:
	if not (map.is_solid(x, row + 1) or map.is_oneway(x, row + 1)):
		return false
	for k in ARENA_HEIGHT:
		if map.is_solid(x, row - k):
			return false
	return true


# ---------------------------------------------------------------- 매 프레임

func _physics_process(delta: float) -> void:
	_t += delta
	_bar = lerpf(_bar, hp_ratio(), 1.0 - exp(-4.0 * delta))
	if act == Act.DEAD:
		_dead_process(delta)
		return
	_update_coop()
	ambient_tick(delta)
	_move_cd = maxf(0.0, _move_cd - delta)
	if phase == 2:
		_summon_cd -= delta
	match act:
		Act.SLEEP:
			_sleep(delta)
		Act.SUMMON:
			_summoning(delta)
		Act.CHASE:
			_chase_player(delta)
		Act.SWEEP_WIND:
			_sweep_wind(delta)
		Act.SWEEP:
			_sweep(delta)
		Act.DASH_WIND:
			_dash_wind(delta)
		Act.DASH:
			_dash(delta)
		Act.LEAP_WIND:
			_leap_wind(delta)
		Act.LEAP:
			_leap(delta)
		Act.VOLLEY:
			_volley(delta)
		Act.SLAM, Act.RECOVER:
			_recovering(delta)
		Act.STAGGER:
			_staggered(delta)
	velocity.y = minf(velocity.y + gravity * delta, 420.0)
	move_and_slide()
	_keep_in_arena()
	_footsteps()
	anim.update(delta)
	sprite.flip_h = facing < 0


func _set_act(a: Act) -> void:
	act = a
	_t = 0.0
	_hits.clear()
	match a:
		Act.SLEEP:
			state = State.CALM
		Act.STAGGER:
			state = State.STAGGER
		Act.DEAD:
			state = State.DEAD
		_:
			state = State.CHASE


## 자는 동안 갑옷이 가끔 삐걱인다 (어디 있는지 들킨다)
func ambient_tick(delta: float) -> void:
	if act != Act.SLEEP:
		return
	_creak -= delta
	if _creak <= 0.0:
		_creak = randf_range(3.5, 5.0)
		make_sound("armor_step", 3.0, 0.5, 0.0, -14.0)


# ---------------------------------------------------------------- 잠과 깨어남

## 아무도 뜰에 들어오지 않았다
func _sleep(delta: float) -> void:
	_halt(delta)
	for p in _players():
		if _in_arena(p.global_position):
			_wake(p)
			return


## 뜰에 사람이 들어섰다: 크게 호령하고 호위 둘을 부른다
func _wake(p: Player) -> void:
	_coop = Stage.current.players.size() > 1
	max_hp = base_hp + (coop_bonus_hp if _coop else 0)
	hp = max_hp
	_bar = 1.0
	phase = 1
	target_player = p
	_face(p.global_position.x)
	_start_summon(2, true)


func _start_summon(count: int, big: bool) -> void:
	_set_act(Act.SUMMON)
	_to_call = count
	velocity.x = 0.0
	anim.play("summon", true)
	_cue("royal_roar", 18.0, 1.0, 1.0)
	if big and SoundVision.current:
		SoundVision.current.big_sound(0.6, 1.2)
	Fx.shake(4.0)
	_summon_cd = summon_every


func _summoning(delta: float) -> void:
	_halt(delta)
	if _to_call > 0 and _t >= 0.6:
		_call_guards(_to_call)
		_to_call = 0
	if _t >= 1.25:
		_set_act(Act.CHASE)
		_move_cd = 0.6


## 뜰 양쪽 끝에서 호위가 갑옷 소리를 내며 달려 나온다
func _call_guards(count: int) -> void:
	var spots: Array[float] = [arena_left + 20.0, arena_right - 20.0]
	var near := _nearest_player()
	for i in count:
		var g: RoyalGuard = GUARD.instantiate()
		g.spawn_id = -1
		g.max_hp = guard_hp
		g.position = Vector2(spots[i % spots.size()], floor_y)
		g.facing = 1 if g.position.x < global_position.x else -1
		Stage.current.entities.add_child(g)
		g.make_sound("armor_step", 6.0, 0.9, 0.0, -2.0)
		if near:
			g.rally(near)
		_guards.append(g)


func _alive_guards() -> int:
	var n := 0
	for g in _guards:
		if is_instance_valid(g) and g.state != State.DEAD:
			n += 1
	return n


# ---------------------------------------------------------------- 쫓기와 수 고르기

func _chase_player(delta: float) -> void:
	var p := _nearest_player()
	if p == null:
		_halt(delta)
		anim.play("idle")
		return
	target_player = p
	if _flinch > 0.0:
		_flinch -= delta
		_halt(delta)
		return
	if not _in_arena(p.global_position):
		# 뜰 밖으로 물러난 사람은 쫓지 않고 그쪽을 노려보며 기다린다
		_halt(delta)
		_face(p.global_position.x)
		anim.play("idle")
		return
	var dx := p.global_position.x - global_position.x
	_face(p.global_position.x)
	if _phase_roar:
		_phase_roar = false
		_start_summon(maxi(1, 2 - _alive_guards()), true)
		return
	if _move_cd <= 0.0:
		if phase == 2 and _summon_cd <= 0.0 and _alive_guards() < 2:
			_start_summon(2 - _alive_guards(), false)
		else:
			_choose_move(absf(dx))
		return
	# 너무 붙지 않게 걸어서 다가간다
	if absf(dx) > 34.0:
		velocity.x = move_toward(velocity.x, signf(dx) * _walk_speed(), 400.0 * delta)
		anim.play("walk")
	else:
		_halt(delta)
		anim.play("idle")


## 거리에 따라 수를 고른다. 같은 수를 잇달아 쓰는 일은 줄인다.
func _choose_move(dist: float) -> void:
	var weights := {}
	if dist < 64.0:
		weights = {Move.SWEEP: 5, Move.LEAP: 1, Move.DASH: 1}
	elif dist < 150.0:
		weights = {Move.DASH: 4, Move.LEAP: 3, Move.VOLLEY: 2}
	else:
		weights = {Move.LEAP: 3, Move.VOLLEY: 3, Move.DASH: 2}
	if weights.has(_last_move):
		weights[_last_move] = maxi(1, int(weights[_last_move]) - 2)
	var total := 0
	for w in weights.values():
		total += int(w)
	var pick := randi() % total
	for m in weights:
		pick -= int(weights[m])
		if pick < 0:
			start_move(m)
			return


func start_move(m: Move) -> void:
	_last_move = m
	match m:
		Move.SWEEP:
			_wind(Act.SWEEP_WIND, "sweep_wind", sweep_wind)
		Move.DASH:
			_wind(Act.DASH_WIND, "dash_wind", dash_wind)
		Move.LEAP:
			_wind(Act.LEAP_WIND, "leap_wind", leap_wind)
		Move.VOLLEY:
			_start_volley()


## 모든 공격의 시작: 칼 뽑는 소리 (규칙: 공격 0.4초 넘게 전)
func _wind(next: Act, anim_name: String, seconds: float) -> void:
	_set_act(next)
	_len = maxf(MIN_WIND, seconds * (0.85 if phase == 2 else 1.0))
	_glinted = false
	velocity.x = 0.0
	anim.play(anim_name, true)
	_cue(draw_sound, 9.0, 0.0, 0.8)


## 공격 직전 칼날이 번쩍인다: 그 자세가 하얗게 남는다
func _glint() -> void:
	_glinted = true
	var last: int = int(anim.table[anim.current]["frames"]) - 1
	if anim.current != "volley":
		anim.set_frame_index(last)
	reveal(1.0, 0.5, SoundVision.COL_FLASH)


func _wind_tick(delta: float) -> void:
	_halt(delta)
	# 준비 앞쪽 절반까지는 사람 쪽으로 몸을 돌린다
	if _t < _len * 0.5 and is_instance_valid(target_player) and not target_player.downed:
		_face(target_player.global_position.x)
	if not _glinted and _t >= _len - GLINT_BEFORE:
		_glint()


# ---------------------------------------------------------------- 휘두르기

func _sweep_wind(delta: float) -> void:
	_wind_tick(delta)
	if _t >= _len:
		_set_act(Act.SWEEP)
		anim.play("sweep", true)
		velocity.x = facing * 60.0
		_cue("great_swing", 7.0, -2.0, 0.9)
		Fx.shake(2.0)


func _sweep(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
	if _t <= 0.2 and _hit_players(sweep_rect(), 2, true):
		return
	if _t < 0.3:
		return
	if phase == 2 and not _second_sweep:
		# 둘째 국면: 돌아서며 한 번 더 벤다 (다시 칼 뽑는 소리부터)
		_second_sweep = true
		_wind(Act.SWEEP_WIND, "sweep_wind", MIN_WIND)
		return
	_second_sweep = false
	_recover(0.85)


## 큰칼은 머리 위에서 발밑까지 앞을 넓게 가른다
func sweep_rect() -> Rect2:
	var x0 := global_position.x - 10.0 if facing > 0 else global_position.x - 62.0
	return Rect2(x0, global_position.y - 54.0, 72.0, 54.0)


# ---------------------------------------------------------------- 돌진

func _dash_wind(delta: float) -> void:
	_wind_tick(delta)
	if _t >= _len:
		_set_act(Act.DASH)
		anim.play("dash", true)
		_cue("great_swing", 8.0, -1.0, 0.7)
		Fx.dust(global_position, 8, -float(facing))


func _dash(delta: float) -> void:
	velocity.x = facing * dash_speed * (1.12 if phase == 2 else 1.0)
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.05
		reveal(0.7, 0.35)
	if _hit_players(dash_rect(), 1, true):
		return
	var at_edge := (facing > 0 and global_position.x >= arena_right - 22.0) \
		or (facing < 0 and global_position.x <= arena_left + 22.0)
	if _t >= 0.42 or at_edge or is_on_wall():
		velocity.x = facing * 60.0
		anim.play("dash_end", true)
		_recover(0.9)


## 몸 앞쪽 (칼끝을 앞세우고 달려든다)
func dash_rect() -> Rect2:
	var x0 := global_position.x - 8.0 if facing > 0 else global_position.x - 30.0
	return Rect2(x0, global_position.y - 44.0, 38.0, 44.0)


# ---------------------------------------------------------------- 내려찍기

func _leap_wind(delta: float) -> void:
	_wind_tick(delta)
	if _t < _len:
		return
	# 뛰는 순간 사람이 선 자리로
	var to := global_position.x
	if is_instance_valid(target_player) and not target_player.downed:
		to = target_player.global_position.x
	to = clampf(to, arena_left + 24.0, arena_right - 24.0)
	_set_act(Act.LEAP)
	_face(to)
	velocity = Vector2((to - global_position.x) / leap_time, -gravity * leap_time * 0.5)
	anim.play("leap_rise", true)
	_cue("great_swing", 6.0, -4.0, 0.6)
	Fx.dust(global_position, 10)


func _leap(delta: float) -> void:
	if velocity.y > 0.0 and anim.current != "leap_fall":
		anim.play("leap_fall")
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.08
		reveal(0.5, 0.4)
	if (_t > 0.15 and is_on_floor()) or _t > leap_time * 2.5:
		_land()


## 쿵: 떨어진 자리를 치고, 땅울림이 양옆으로 퍼진다 (뛰어넘거나 발판 위로 피한다)
func _land() -> void:
	velocity.x = 0.0
	_set_act(Act.SLAM)
	_len = 1.0
	anim.play("slam", true)
	_cue("slam", 14.0, 0.0, 1.0)
	Fx.shake(6.0)
	Fx.hitstop(0.05)
	Fx.dust(global_position + Vector2(-12.0, 0.0), 10, -1.0)
	Fx.dust(global_position + Vector2(12.0, 0.0), 10, 1.0)
	Fx.sparks(global_position + Vector2(facing * 22.0, -2.0), SoundVision.COL_ENEMY, 10, Vector2(0.0, -1.0), 110.0)
	_hit_players(Rect2(global_position.x - 30.0, global_position.y - 40.0, 60.0, 40.0), 2, false)
	var ring := ShockRing.new()
	ring.source = self
	ring.position = global_position
	ring.speed = 150.0 if phase == 1 else 180.0
	ring.max_radius = maxf(global_position.x - arena_left, arena_right - global_position.x)
	Stage.current.effects.add_child(ring)
	_follow_up = phase == 2


# ---------------------------------------------------------------- 화살비

func _start_volley() -> void:
	_set_act(Act.VOLLEY)
	_glinted = false
	_fired = false
	velocity.x = 0.0
	anim.play("volley", true)
	_cue("royal_roar", 12.0, -6.0, 1.15)


func _volley(delta: float) -> void:
	_halt(delta)
	if not _glinted and _t >= 0.3:
		_glint()
	if not _fired and _t >= 0.45:
		_fired = true
		_rain_arrows()
	if _t >= 1.0:
		_recover(0.5)


## 사람이 선 자리마다 한 대, 나머지는 그 둘레에 흩어서
func _rain_arrows() -> void:
	var people := _players()
	if people.is_empty():
		return
	var spots: Array[float] = []
	for p in people:
		spots.append(p.global_position.x)
	var n := volley_count + (3 if phase == 2 else 0)
	while spots.size() < n:
		var around: Player = people[randi() % people.size()]
		spots.append(around.global_position.x + randf_range(-72.0, 72.0))
	var kept: Array[RoyalArrow] = []
	for a in _arrows:
		if is_instance_valid(a):
			kept.append(a)
	_arrows = kept
	for i in spots.size():
		var arrow := RoyalArrow.new()
		arrow.source = self
		arrow.delay = i * 0.09
		arrow.position = Vector2(clampf(spots[i], arena_left + 8.0, arena_right - 8.0), floor_y)
		Stage.current.effects.add_child(arrow)
		_arrows.append(arrow)


# ---------------------------------------------------------------- 쉬기와 비틀거리기

func _recover(seconds: float) -> void:
	_set_act(Act.RECOVER)
	_len = seconds
	_move_cd = 1.0 if phase == 1 else 0.6


func _recovering(delta: float) -> void:
	_halt(delta)
	if anim.done and anim.current != "idle":
		anim.play("idle")
	if _t < _len:
		return
	if _follow_up:
		_follow_up = false
		if is_instance_valid(target_player) and absf(target_player.global_position.x - global_position.x) < 70.0:
			start_move(Move.SWEEP)
			return
	if act == Act.SLAM:
		_move_cd = 1.0 if phase == 1 else 0.6
	_set_act(Act.CHASE)


## 받아쳐졌다: 크게 비틀거린다. 그동안은 두 배로 아프다.
func stagger(seconds: float) -> void:
	_set_act(Act.STAGGER)
	_len = maxf(seconds, STAGGER_TIME)
	_second_sweep = false
	_follow_up = false
	velocity.x = -facing * 80.0
	anim.play("stagger", true)
	_cue("grunt", 5.0, -2.0, 0.6)


func _staggered(delta: float) -> void:
	_halt(delta)
	if _t >= _len:
		_set_act(Act.CHASE)
		_move_cd = 0.3


# ---------------------------------------------------------------- 치고 맞기

## 범위 안의 사람을 친다 (한 동작에 한 번씩). 받아쳐졌으면 true.
func _hit_players(rect: Rect2, dmg: int, parryable: bool) -> bool:
	for p in _players():
		if _hits.has(p) or not rect.intersects(p.hurt_rect()):
			continue
		_hits[p] = true
		match p.receive_attack(self, dmg, center()):
			Player.Defense.PARRIED:
				if parryable:
					stagger(STAGGER_TIME)
					return true
			Player.Defense.BLOCKED:
				# 막아도 큰 칼에 밀려난다
				p.velocity.x = signf(p.global_position.x - global_position.x) * 190.0
	return false


func is_hittable() -> bool:
	return act != Act.DEAD


## 아직 쓰러뜨리지 못했나 (남은 요괴 수에 하나로 들어간다)
func is_threat() -> bool:
	return act != Act.DEAD


## 갑옷 위로 베인다. 움찔하지 않고 하던 공격을 잇는다. 받아쳐 비틀거리는 동안은 두 배.
func receive_hit(attacker: Player, dmg: int, _kind: String) -> bool:
	if not is_hittable():
		return false
	var side := signf(attacker.global_position.x - global_position.x)
	var heavy := act == Act.STAGGER
	if heavy:
		dmg *= STAGGER_MULT
	hp -= dmg
	_hit_feedback(side, heavy)
	reveal(0.9, 0.6)
	if act == Act.SLEEP:
		_wake(attacker)
	if hp <= 0:
		_defeat(attacker)
		return true
	if phase == 1 and hp * 2 <= max_hp:
		phase = 2
		_phase_roar = true
	if act == Act.CHASE or act == Act.RECOVER:
		_flinch = FLINCH_TIME
		anim.play("hurt", true)
	return true


func die(killer: Player, _quiet: bool) -> void:
	_defeat(killer)


## 쓰러진다: 큰 울림과 함께 호위도 함께 쓰러지고, 떨어지던 화살은 사라진다.
func _defeat(killer: Player) -> void:
	_set_act(Act.DEAD)
	_dead_t = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	velocity.x = signf(global_position.x - killer.global_position.x) * 30.0
	anim.play("die", true)
	var at := center()
	Sfx.play_at("royal_roar", at, 0.0, 0.62)
	Sfx.play_at("enemy_die", at, 0.0, 0.7)
	killer.make_noise(18.0, 1.0, 0.6, "clang_kill", 0.0, true, at)
	if SoundVision.current:
		SoundVision.current.big_sound(0.9, 1.6)
	Fx.hitstop(0.3)
	Fx.shake(7.0)
	Fx.sparks(at, SoundVision.COL_FLASH, 22, Vector2.ZERO, 140.0)
	Fx.flash(at, SoundVision.COL_FLASH, 16.0, true)
	reveal(1.0, 2.4)
	for g in _guards:
		if is_instance_valid(g) and g.state != State.DEAD:
			g.die(killer, true)
	_guards.clear()
	for a in _arrows:
		if is_instance_valid(a):
			a.queue_free()
	_arrows.clear()
	if Stage.current:
		Stage.current.on_boss_defeated()


## 이어하기: 저장 전에 쓰러뜨렸으면 쓰러진 몸 그대로 누워 있고 정수가 곧 드러난다
func lie_defeated() -> void:
	_set_act(Act.DEAD)
	remove_from_group("enemies")
	collision_layer = 0
	hp = 0
	_bar = 0.0
	_corpse_shown = true
	_dead_t = CORPSE_DELAY
	anim.play("die", true)
	anim.set_frame_index(int(anim.table["die"]["frames"]) - 1)
	anim.done = true


## 쓰러진 몸은 그대로 남고, 조금 뒤 몸속 정수가 드러난다
func _dead_process(delta: float) -> void:
	_dead_t += delta
	velocity.x = move_toward(velocity.x, 0.0, 200.0 * delta)
	velocity.y = minf(velocity.y + gravity * delta, 420.0)
	move_and_slide()
	anim.update(delta)
	sprite.flip_h = facing < 0
	if not _corpse_shown and _dead_t > 0.9:
		_corpse_shown = true
		make_sound("land", 6.0, 0.8, 0.0, -2.0, false)
		Fx.dust(global_position, 12)
		reveal(0.9, 2.4)
	if essence == null and _dead_t >= CORPSE_DELAY:
		essence = Essence.new()
		essence.body = self
		essence.position = global_position + Vector2(0.0, -12.0)
		Stage.current.entities.add_child(essence)


# ---------------------------------------------------------------- 듣기와 체력 막대

## 사람 소리를 들으면 그쪽을 노린다 (자는 동안에는 뜰에 들어와야 깨어난다)
func hear(_pos: Vector2, _loudness: float, src: Object) -> void:
	if src is Player and act != Act.SLEEP and act != Act.DEAD:
		target_player = src


func hp_ratio() -> float:
	return clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)


## HUD 체력 막대 (맞은 만큼 천천히 따라 줄어드는 몫)
func bar_ratio() -> float:
	return _bar


func bar_visible() -> bool:
	return act != Act.SLEEP and (act != Act.DEAD or _dead_t < 1.2)


# ---------------------------------------------------------------- 다시 시작과 2인

## 모두 쓰러져 장승에서 다시 시작하면 대왕 요괴도 처음으로
func _reset() -> void:
	if act == Act.DEAD:
		return
	for g in _guards:
		if is_instance_valid(g):
			g.queue_free()
	_guards.clear()
	for a in _arrows:
		if is_instance_valid(a):
			a.queue_free()
	_arrows.clear()
	global_position = home
	velocity = Vector2.ZERO
	max_hp = base_hp
	hp = max_hp
	_bar = 1.0
	phase = 1
	_second_sweep = false
	_follow_up = false
	_phase_roar = false
	_flinch = 0.0
	facing = _home_facing
	_set_act(Act.SLEEP)
	anim.play("idle", true)


## 2P 가 싸움 도중 들어오면 체력이 조금 는다.
func _update_coop() -> void:
	var now_coop := Stage.current.players.size() > 1
	if now_coop and not _coop and act != Act.SLEEP:
		max_hp += coop_bonus_hp
		hp += coop_bonus_hp
	_coop = now_coop


# ---------------------------------------------------------------- 도우미

## 소리와 함께 그 순간의 모습이 남는다 (큰 몸이라 낮은 음으로)
func _cue(sound: String, radius: float, db: float, pitch: float) -> void:
	if SoundVision.current:
		SoundVision.current.emit(center(), SoundVision.Ch.ENEMY, radius, 1.0, 0.0, self)
	Sfx.play_at(sound, center(), db, pitch * randf_range(0.97, 1.03))
	reveal(1.0, 1.1)


func _walk_speed() -> float:
	return walk_speed * (1.25 if phase == 2 else 1.0)


func _face(x: float) -> void:
	if absf(x - global_position.x) > 2.0:
		facing = 1 if x > global_position.x else -1


## 서 있는 사람 가운데 가장 가까운 사람 (뜰 안에 있는 사람 먼저)
func _nearest_player() -> Player:
	var best: Player = null
	var best_d := INF
	for p in _players():
		var d := absf(p.global_position.x - global_position.x)
		if not _in_arena(p.global_position):
			d += 10000.0
		if d < best_d:
			best_d = d
			best = p
	return best


func _in_arena(pos: Vector2) -> bool:
	return pos.x > arena_left and pos.x < arena_right \
		and pos.y > floor_y - (ARENA_HEIGHT + 3) * LevelMap.TILE and pos.y <= floor_y + 4.0


## 뜰 밖으로는 나가지 않는다
func _keep_in_arena() -> void:
	if act == Act.SLEEP:
		return
	var lo := arena_left + 18.0
	var hi := arena_right - 18.0
	if global_position.x < lo or global_position.x > hi:
		global_position.x = clampf(global_position.x, lo, hi)
		velocity.x = 0.0
