extends Node
## 헤드리스 협동 점검: 2P 참여, 무녀 기술, 부적 패링, 부활, 멀어지면 데려오기, 둘 다 쓰러짐, 나가기.
## 실행: godot --headless --path . res://tests/coop_test.tscn
## 마지막 줄에 "COOP OK" 가 찍히면 통과.

const STAGE_SCENE := preload("res://scenes/stage/stage.tscn")
const BANDIT := preload("res://scenes/enemy/bandit.tscn")

var stage: Stage
var p1: Player
var p2: Player
var _failed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var data := StageData.new()
	data.title = "경기장"
	data.map_path = "res://tests/arena.txt"
	data.theme = "bamboo"
	stage = STAGE_SCENE.instantiate()
	stage.data = data
	add_child(stage)
	_run()


func _run() -> void:
	await _frames(10)
	p1 = stage.players[0]
	await _join()
	await _bell_and_purify()
	await _talisman_parry()
	await _revive()
	await _keep_together()
	await _both_down()
	await _leave()
	if not _failed:
		print("COOP OK")
		Sfx.quit_game(0)


# ---------------------------------------------------------------- 장면들

## 숫자패드 Enter 로 2P 가 들어온다
func _join() -> void:
	_check(stage.players.size() == 1, "처음부터 2P 가 있음")
	_key(KEY_KP_ENTER, true)
	await _frames(2)
	_key(KEY_KP_ENTER, false)
	await _frames(10)
	_check(stage.players.size() == 2, "2P 가 들어오지 않음")
	p2 = stage.players[1]
	_check(p2 is Miko, "2P 가 무녀가 아님")
	_check(Controls.slot(1).active and Controls.slot(1).kb_layout == "kb2", "2P 입력 자리가 열리지 않음")
	_check(p2.global_position.distance_to(p1.global_position) < 30.0, "2P 가 1P 곁에 나타나지 않음")
	# 2P 는 오른쪽 키로 움직인다
	var x := p2.global_position.x
	_key(KEY_RIGHT, true)
	await _frames(20)
	_key(KEY_RIGHT, false)
	_check(p2.global_position.x > x + 10.0, "2P 가 방향키로 움직이지 않음")
	_check(absf(p1.velocity.x) < 1.0, "2P 키에 1P 가 움직임")
	print("2P 참여: 됨")
	await _frames(20)


## 방울은 넓게 퍼지고, 길게 눌렀다 떼면 정화
func _bell_and_purify() -> void:
	_key(KEY_KP_3, true)
	await _frames(3)
	_key(KEY_KP_3, false)
	await _frames(2)
	var bell := false
	for w in stage.vision.waves:
		if w.channel == SoundVision.Ch.P2 and w.reveals_hidden:
			bell = true
	_check(bell, "방울 소리가 나지 않음")
	_check(p2.sound_cooldown_ratio() > 0.5, "방울 대기 시간이 없음")
	await _frames(20)
	_key(KEY_KP_1, true)
	await _frames(50)
	_key(KEY_KP_1, false)
	await _frames(3)
	_check(stage.vision.is_purified(p2.global_position), "정화가 되지 않음")
	_check(p2.special_cooldown_ratio() > 0.5, "정화 대기 시간이 없음")
	print("방울과 정화: 됨")
	await _frames(40)


## 무녀가 때맞춰 막으면 적이 검객의 패링보다 오래 굳는다
func _talisman_parry() -> void:
	await _place(p1, Vector2i(5, 10), 1)
	await _place(p2, Vector2i(20, 10), 1)
	var b := _spawn(BANDIT, Vector2i(24, 10), -1)
	b.patrol_range = 0.0
	b._alert(p2.global_position, p2)
	var waited := 0
	while b.state != Enemy.State.WINDUP and waited < 240:
		await _frames(1)
		waited += 1
	_check(b.state == Enemy.State.WINDUP, "산적이 무녀에게 칼을 뽑지 않음")
	await _frames(14)
	_key(KEY_KP_2, true)
	await _frames(12)
	_key(KEY_KP_2, false)
	_check(b.state == Enemy.State.STAGGER, "부적 패링이 되지 않음 (상태 %d)" % b.state)
	_check(p2.parry_stun > p1.parry_stun, "부적이 검보다 오래 묶지 않음")
	# 부채로 두 번 쳐서 마무리
	await _frames(4)
	for i in 2:
		_key(KEY_KP_1, true)
		await _frames(3)
		_key(KEY_KP_1, false)
		await _frames(26)
	_check(b.state == Enemy.State.DEAD, "굳은 적이 부채에 죽지 않음")
	print("부적 패링과 부채: 됨")
	await _frames(30)


## 쓰러진 2P 곁에서 1P 가 막기를 길게 누르면 일어난다
func _revive() -> void:
	await _place(p1, Vector2i(10, 10), 1)
	await _place(p2, Vector2i(12, 10), -1)
	p2.hp = 1
	p2.take_damage(1, p2.global_position + Vector2(10, 0))
	_check(p2.downed, "2P 가 쓰러지지 않음")
	await _frames(30)
	_check(not p1.downed and stage._respawn_timer <= 0.0, "한 명만 쓰러졌는데 다시 시작하려 함")
	# 1P 가 걸어가서 곁에 선다
	_key(KEY_D if p2.global_position.x > p1.global_position.x else KEY_A, true)
	var walked := 0
	while absf(p2.global_position.x - p1.global_position.x) > 12.0 and walked < 120:
		await _frames(1)
		walked += 1
	_key(KEY_D, false)
	_key(KEY_A, false)
	await _frames(5)
	_check(stage.can_help(p2), "곁에 있는데 도울 수 없음")
	# 잠깐 누르다 떼면 고리가 도로 빠진다
	_key(KEY_K, true)
	await _frames(30)
	_key(KEY_K, false)
	var partial := p2.revive_progress
	_check(partial > 0.2 and p2.downed, "부활이 차오르지 않음")
	await _frames(30)
	_check(p2.revive_progress < partial, "손을 떼도 부활 고리가 줄지 않음")
	_key(KEY_K, true)
	var waited := 0
	while p2.downed and waited < 200:
		await _frames(1)
		waited += 1
	_key(KEY_K, false)
	_check(not p2.downed and p2.hp == 2, "부활하지 않음")
	print("부활: 됨 (%d프레임)" % waited)
	await _frames(30)


## 너무 멀어지면 뒤처진 쪽을 앞사람 곁으로 데려온다
func _keep_together() -> void:
	await _place(p1, Vector2i(6, 10), 1)
	await _place(p2, Vector2i(30, 10), 1)
	await _frames(5)
	var gap := absf(p2.global_position.x - p1.global_position.x)
	_check(gap < Stage.APART_X, "멀어진 1P 를 데려오지 않음 (%.0f)" % gap)
	_check(p1.global_position.x > 400.0, "앞선 2P 쪽이 아니라 뒤로 데려감")
	# 쓰러진 사람도 데려온다
	await _place(p1, Vector2i(10, 10), 1)
	await _place(p2, Vector2i(12, 10), 1)
	p1.hp = 1
	p1.take_damage(1, p1.global_position + Vector2(-10, 0))
	await _frames(10)
	p2.teleport_to(stage.map.cell_feet(Vector2i(34, 10)))
	await _frames(10)
	_check(absf(p2.global_position.x - p1.global_position.x) < Stage.APART_X, "쓰러진 1P 를 데려오지 않음")
	p1.revive(p1.max_hp)
	print("멀어지면 데려오기: 됨")
	await _frames(30)


## 둘 다 쓰러지면 장승(처음 자리)에서 함께 다시 시작
func _both_down() -> void:
	await _place(p1, Vector2i(20, 10), 1)
	await _place(p2, Vector2i(22, 10), 1)
	var before := Game.deaths
	for p in [p1, p2]:
		p.hp = 1
		p.take_damage(1, p.global_position + Vector2(10, 0))
	await _frames(int(Stage.RESPAWN_DELAY * 60.0) + 30)
	_check(not p1.downed and not p2.downed, "둘 다 일어나지 않음")
	_check(p1.hp == p1.max_hp and p2.hp == p2.max_hp, "체력이 다 차지 않음")
	_check(p1.global_position.distance_to(stage.respawn_point) < 30.0, "장승 자리로 돌아가지 않음")
	_check(Game.deaths == before + 1, "쓰러짐 횟수가 한 번이 아님")
	print("둘 다 쓰러짐: 됨")
	await _frames(30)


## 2P 가 나가면 1P 혼자 계속한다
func _leave() -> void:
	stage.remove_second_player()
	await _frames(5)
	_check(stage.players.size() == 1, "2P 가 나가지 않음")
	_check(not Controls.slot(1).active, "2P 입력 자리가 닫히지 않음")
	# 나간 뒤에도 소리와 적이 멀쩡히 돈다
	var b := _spawn(BANDIT, Vector2i(14, 10), -1)
	b.patrol_range = 0.0
	_key(KEY_L, true)
	await _frames(3)
	_key(KEY_L, false)
	await _frames(60)
	_check(b.state != Enemy.State.CALM, "나간 뒤 적이 소리를 못 들음")
	# 다시 들어올 수도 있다
	_key(KEY_KP_ENTER, true)
	await _frames(2)
	_key(KEY_KP_ENTER, false)
	await _frames(5)
	_check(stage.players.size() == 2, "다시 들어오지 못함")
	stage.remove_second_player()
	await _frames(10)
	print("2P 나가기와 다시 들어오기: 됨")


# ---------------------------------------------------------------- 도우미

func _spawn(scene: PackedScene, cell: Vector2i, facing: int) -> Enemy:
	var e: Enemy = scene.instantiate()
	e.facing = facing
	e.position = stage.map.cell_feet(cell)
	stage.entities.add_child(e)
	return e


func _place(p: Player, cell: Vector2i, facing: int) -> void:
	p.respawn_at(stage.map.cell_feet(cell))
	p.facing = facing
	stage.camera.snap_to_target()
	await _frames(24)
	p.invincible = 0.0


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
	push_error("COOP FAIL: " + msg)
	Sfx.quit_game(1)
