extends Node
## 헤드리스 전투 점검: 경기장 맵에서 적을 하나씩 세워 놓고 키 입력을 흉내 낸다.
## 실행: godot --headless --path . res://tests/combat_test.tscn
## 마지막 줄에 "COMBAT OK" 가 찍히면 통과.

const STAGE_SCENE := preload("res://scenes/stage/stage.tscn")
const BANDIT := preload("res://scenes/enemy/bandit.tscn")
const ASSASSIN := preload("res://scenes/enemy/assassin.tscn")
const MIMIC := preload("res://scenes/enemy/mimic.tscn")
const DRUM := preload("res://scenes/enemy/drum_yokai.tscn")
const DOKKAEBI := preload("res://scenes/enemy/dokkaebi.tscn")
const WRAITH := preload("res://scenes/enemy/wraith.tscn")
const FOX := preload("res://scenes/enemy/fox.tscn")
const SPIDER := preload("res://scenes/enemy/spider.tscn")
const BURROWER := preload("res://scenes/enemy/burrower.tscn")

var stage: Stage
var player: Player
var _failed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var data := StageData.new()
	data.map_path = "res://tests/arena.txt"
	data.theme = "bamboo"
	stage = STAGE_SCENE.instantiate()
	stage.data = data
	add_child(stage)
	_run()


func _run() -> void:
	await _frames(10)
	player = stage.players[0]
	await _parry_then_kill()
	await _assassinate()
	await _get_hit()
	await _staff_alerts()
	await _iaido()
	await _mimic_and_drum()
	await _combo_counter()
	await _dokkaebi()
	await _wraith()
	await _fox()
	await _spider()
	await _burrower()
	await _spikes()
	await _down_and_respawn()
	if not _failed:
		print("COMBAT OK")
		Sfx.quit_game(0)


# ---------------------------------------------------------------- 장면들

## 칼 뽑는 소리를 듣고 막기 → 패링 → 비틀거리는 동안 두 배로 아프다: 산적(6)을 세 번 베어 쓰러뜨린다
func _parry_then_kill() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var b := _spawn(BANDIT, Vector2i(14, 10), -1)
	b.patrol_range = 0.0
	b._alert(player.global_position, player)
	var waited := 0
	while b.state != Enemy.State.WINDUP and waited < 240:
		await _frames(1)
		waited += 1
	_check(b.state == Enemy.State.WINDUP, "산적이 칼을 뽑지 않음")
	await _frames(14)   # 0.4초 중 0.23초 지나서 막기
	_key(KEY_K, true)
	await _frames(12)
	_key(KEY_K, false)
	_check(b.state == Enemy.State.STAGGER, "패링이 되지 않음 (상태 %d)" % b.state)
	_check(player.hp == player.max_hp, "패링했는데 다침")
	await _frames(4)
	await _slash(20)
	_check(b.hp == b.max_hp - 2 and b.state == Enemy.State.STAGGER, "비틀거리는 적이 두 배로 아프지 않음 (체력 %d)" % b.hp)
	await _slash(20)
	await _slash(20)
	_check(b.state == Enemy.State.DEAD, "비틀거리는 동안 세 번 베었는데 쓰러지지 않음 (체력 %d)" % b.hp)
	print("패링 후 처치: 됨")
	await _frames(30)


## 등 돌린 적에게 몰래 다가가 베면 세 배로 아프고 놀라 비틀거린다. 그 사이 마저 베면 소리 없이 끝난다.
func _assassinate() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var before := Game.assassinations
	var b := _spawn(BANDIT, Vector2i(14, 10), 1)
	b.patrol_range = 0.0
	await _frames(5)
	_key(KEY_SHIFT, true)
	_key(KEY_D, true)
	var waited := 0
	while b.global_position.x - player.global_position.x > 22.0 and waited < 300:
		await _frames(1)
		waited += 1
	_key(KEY_D, false)
	_check(b.state == Enemy.State.CALM, "몰래 다가갔는데 들킴 (상태 %d)" % b.state)
	await _slash(15)
	_key(KEY_SHIFT, false)
	_check(b.hp == b.max_hp - 3, "등 뒤를 벴는데 세 배로 아프지 않음 (체력 %d)" % b.hp)
	_check(b.state == Enemy.State.STAGGER, "몰래 베인 적이 비틀거리지 않음 (상태 %d)" % b.state)
	_check(Game.assassinations == before + 1, "암살로 세지 않음")
	await _slash(20)
	await _slash(20)
	_check(b.state == Enemy.State.DEAD, "놀란 적을 마저 베었는데 쓰러지지 않음 (체력 %d)" % b.hp)
	print("암살: 됨")
	await _frames(30)


## 막지 않으면 맞는다
func _get_hit() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var a := _spawn(ASSASSIN, Vector2i(12, 10), -1)
	a._alert(player.global_position, player)
	var hp := player.hp
	var waited := 0
	while player.hp == hp and waited < 180:
		await _frames(1)
		waited += 1
	_check(player.hp == hp - 1, "자객에게 맞지 않음")
	print("피격: 됨 (%d → %d)" % [hp, player.hp])
	a.queue_free()
	await _frames(70)


## 지팡이 소리를 들은 적이 다가온다
func _staff_alerts() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var b := _spawn(BANDIT, Vector2i(17, 10), -1)
	b.patrol_range = 0.0
	await _frames(5)
	_key(KEY_L, true)
	await _frames(3)
	_key(KEY_L, false)
	await _frames(40)
	_check(b.state == Enemy.State.CHASE or b.state == Enemy.State.SUSPICIOUS, "지팡이 소리를 못 들음 (상태 %d)" % b.state)
	print("지팡이 소리로 적이 옴: 됨")
	b.queue_free()
	await _frames(10)


## 길게 눌렀다 떼면 발도: 세 대만큼 아프다 (산적은 버틴다)
func _iaido() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var b := _spawn(BANDIT, Vector2i(14, 10), -1)
	b.patrol_range = 0.0
	b._alert(player.global_position + Vector2(-200, 0), player)  # 엉뚱한 곳을 쫓게
	_key(KEY_J, true)
	await _frames(40)
	_key(KEY_J, false)
	await _frames(30)
	_check(b.hp == b.max_hp - 3, "발도가 세 대만큼 아프지 않음 (체력 %d)" % b.hp)
	print("발도: 됨")
	b.queue_free()
	await _frames(30)


## 흉내 요괴는 가짜 파동을 내고, 북 요괴는 북을 쳐서 귀를 먹먹하게 한다
func _mimic_and_drum() -> void:
	await _reset_player(Vector2i(6, 10), 1)
	var m := _spawn(MIMIC, Vector2i(26, 10), -1)
	var d := _spawn(DRUM, Vector2i(17, 10), -1)
	var saw_fake := false
	var saw_deaf := false
	for i in 360:
		await _frames(1)
		for w in stage.vision.waves:
			if w.fake:
				saw_fake = true
		if stage.vision.deaf > 0.2:
			saw_deaf = true
		if saw_fake and saw_deaf:
			break
	_check(saw_fake, "흉내 요괴가 가짜 소리를 내지 않음")
	_check(saw_deaf, "북 소리에 귀가 먹먹해지지 않음")
	print("흉내 요괴 가짜 파동, 북 요괴 먹먹함: 됨")
	m.queue_free()
	d.queue_free()
	await _frames(150)


## 연달아 맞으면 두 대까지만 움찔하고, 그다음엔 맞으면서 곧바로 칼을 뽑는다
func _combo_counter() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var b := _spawn(BANDIT, Vector2i(12, 10), -1)
	b.patrol_range = 0.0
	b._alert(player.global_position + Vector2(-200, 0), player)
	await _frames(2)
	b.receive_hit(player, 1, "slash")
	_check(b.state == Enemy.State.HURT, "처음 맞고 움찔하지 않음 (상태 %d)" % b.state)
	b.receive_hit(player, 1, "slash")
	_check(b.state == Enemy.State.WINDUP, "연달아 맞았는데 반격하지 않음 (상태 %d)" % b.state)
	b.receive_hit(player, 1, "slash")
	_check(b.state == Enemy.State.WINDUP, "반격 중에 맞고 멈춤 (상태 %d)" % b.state)
	print("연달아 맞으면 반격: 됨")
	b.queue_free()
	await _frames(70)


## 도깨비: 방망이를 치켜드는 동안 맞아도 멈추지 않고, 내려치면 땅울림이 퍼진다
func _dokkaebi() -> void:
	await _reset_player(Vector2i(8, 10), 1)
	var g := _spawn(DOKKAEBI, Vector2i(11, 10), -1)
	g.patrol_range = 0.0
	g._alert(player.global_position, player)
	await _until(func() -> bool: return g.state == Enemy.State.WINDUP, 240)
	_check(g.state == Enemy.State.WINDUP, "도깨비가 방망이를 치켜들지 않음")
	g.receive_hit(player, 1, "slash")
	_check(g.state == Enemy.State.WINDUP, "도깨비가 맞고 멈춤 (상태 %d)" % g.state)
	var quake := false
	for i in 60:
		await _frames(1)
		for n in stage.effects.get_children():
			if n is ShockRing:
				quake = true
		if quake:
			break
	_check(quake, "도깨비가 내려쳐도 땅울림이 없음")
	_check(g.hp == g.max_hp - 1 and g.max_hp >= 10, "도깨비가 단단하지 않음 (체력 %d)" % g.max_hp)
	print("도깨비 방망이와 땅울림: 됨")
	g.queue_free()
	await _frames(120)


## 창귀: 떠 있고, 쫓아와 내리꽂는다
func _wraith() -> void:
	await _reset_player(Vector2i(8, 10), 1)
	var h := _spawn(WRAITH, Vector2i(16, 9), -1)
	var start_y := h.global_position.y
	await _frames(40)
	_check(absf(h.global_position.y - start_y) < 8.0, "창귀가 떠 있지 않음")
	h._alert(player.global_position, player)
	await _until(func() -> bool: return h.state == Enemy.State.STRIKE, 400)
	_check(h.state == Enemy.State.STRIKE, "창귀가 내리꽂지 않음 (상태 %d)" % h.state)
	_check(h.velocity.length() > 100.0, "창귀의 내리꽂기가 느림")
	print("창귀 떠다니기와 내리꽂기: 됨")
	h.queue_free()
	player.heal_full()
	await _frames(70)


## 여우불: 멀리서 불을 뱉는다. 때맞춰 받아치면 불이 되돌아가 여우를 태운다.
func _fox() -> void:
	await _reset_player(Vector2i(8, 10), 1)
	var f := _spawn(FOX, Vector2i(15, 10), -1)
	f.patrol_range = 0.0
	f.chase_speed = 0.0
	f.keep_away = 0.0
	f._alert(player.global_position, player)
	var orb: FoxFire = null
	var seen := false
	var pressed := 0
	for i in 400:
		await _frames(1)
		if orb == null:
			for n in stage.effects.get_children():
				if n is FoxFire:
					orb = n
					seen = true
		if is_instance_valid(orb) and pressed == 0 and orb.global_position.distance_to(player.global_position + Vector2(0, -12)) < 24.0:
			_key(KEY_K, true)
			pressed = i
		if pressed > 0 and i == pressed + 10:
			_key(KEY_K, false)
		if pressed > 0 and not is_instance_valid(orb):
			break
	_key(KEY_K, false)
	_check(seen, "여우가 불을 뱉지 않음")
	_check(player.hp == player.max_hp, "받아쳤는데 불에 데임")
	_check(f.hp <= f.max_hp - FoxFire.RETURN_DAMAGE, "되돌아간 불이 여우를 태우지 않음 (체력 %d)" % f.hp)
	print("여우불 받아치기: 됨")
	if is_instance_valid(f):
		f.queue_free()
	await _frames(70)


## 왕거미: 매달려 있다가 밑으로 지나가면 떨어져 쫓아온다
func _spider() -> void:
	await _reset_player(Vector2i(6, 10), 1)
	var r := _spawn(SPIDER, Vector2i(16, 7), -1)
	await _frames(30)
	_check(r._hanging, "왕거미가 매달리지 않음")
	var hang_y := r.global_position.y
	_check(absf(hang_y - stage.map.cell_feet(Vector2i(16, 7)).y) < 2.0, "매달린 왕거미가 떨어짐")
	player.teleport_to(stage.map.cell_feet(Vector2i(16, 10)))
	await _until(func() -> bool: return not r._hanging, 60)
	_check(not r._hanging, "밑으로 지나가도 떨어지지 않음")
	await _until(func() -> bool: return r.is_on_floor() and not r._dropping, 120)
	_check(r.is_on_floor() and r.is_aware(), "떨어진 왕거미가 쫓지 않음 (상태 %d)" % r.state)
	print("왕거미 떨어져 덮치기: 됨")
	r.queue_free()
	player.heal_full()
	await _frames(70)


## 땅귀: 땅속에서는 벨 수 없다. 곁에 오면 솟구치고, 그 뒤 땅 위에서 벨 수 있다가 다시 파고든다.
func _burrower() -> void:
	await _reset_player(Vector2i(8, 10), 1)
	var u := _spawn(BURROWER, Vector2i(14, 10), -1)
	u.patrol_range = 0.0
	u.surface_time = 1.0
	await _frames(5)
	_check(not u.is_hittable(), "땅속의 땅귀가 베임")
	u._alert(player.global_position, player)
	await _until(func() -> bool: return u.state == Enemy.State.STRIKE, 300)
	_check(u.state == Enemy.State.STRIKE and u.is_hittable(), "땅귀가 솟구치지 않음 (상태 %d)" % u.state)
	player.teleport_to(stage.map.cell_feet(Vector2i(4, 10)))
	await _until(func() -> bool: return not u.is_hittable(), 300)
	_check(not u.is_hittable(), "땅귀가 다시 파고들지 않음")
	print("땅귀 솟구치기와 파고들기: 됨")
	u.queue_free()
	player.heal_full()
	await _frames(70)


## 가시를 밟으면 다치고 안전한 땅으로 돌아온다
func _spikes() -> void:
	await _reset_player(Vector2i(41, 10), 1)
	await _frames(40)
	var hp := player.hp
	_key(KEY_D, true)
	var waited := 0
	while player.hp == hp and waited < 120:
		await _frames(1)
		waited += 1
	_key(KEY_D, false)
	_check(player.hp == hp - 1, "가시에 다치지 않음")
	await _frames(40)
	_check(not stage.spike_at(player.global_position), "가시 위에 남아 있음")
	print("가시: 됨")
	await _frames(70)


## 쓰러지면 장승(처음 자리)에서 다시 시작
func _down_and_respawn() -> void:
	await _reset_player(Vector2i(20, 10), 1)
	await _frames(70)
	player.hp = 1
	player.take_damage(1, player.global_position + Vector2(10, 0))
	_check(player.downed, "체력이 다했는데 쓰러지지 않음")
	await _frames(int(Stage.RESPAWN_DELAY * 60.0) + 30)
	_check(not player.downed and player.hp == player.max_hp, "다시 시작하지 않음")
	print("쓰러짐과 다시 시작: 됨")


# ---------------------------------------------------------------- 도우미

## 한 번 베고 기다린다
func _slash(wait: int) -> void:
	_key(KEY_J, true)
	await _frames(3)
	_key(KEY_J, false)
	await _frames(wait)


func _until(cond: Callable, limit: int) -> void:
	for i in limit:
		if cond.call():
			return
		await _frames(1)


func _spawn(scene: PackedScene, cell: Vector2i, facing: int) -> Enemy:
	var e: Enemy = scene.instantiate()
	e.facing = facing
	e.position = stage.map.cell_feet(cell)
	stage.entities.add_child(e)
	return e


## 자리를 옮기고, 다시 시작할 때 걸리는 잠깐의 조작 잠금이 풀릴 때까지 기다린다.
func _reset_player(cell: Vector2i, facing: int) -> void:
	player.respawn_at(stage.map.cell_feet(cell))
	player.facing = facing
	stage.camera.snap_to_target()
	await _frames(24)
	player.invincible = 0.0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _check(ok: bool, msg: String) -> void:
	if ok or _failed:
		return
	_failed = true
	push_error("COMBAT FAIL: " + msg)
	Sfx.quit_game(1)
