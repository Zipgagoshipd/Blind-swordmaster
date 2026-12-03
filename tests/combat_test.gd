extends Node
## 헤드리스 전투 점검: 경기장 맵에서 적을 하나씩 세워 놓고 키 입력을 흉내 낸다.
## 실행: godot --headless --path . res://tests/combat_test.tscn
## 마지막 줄에 "COMBAT OK" 가 찍히면 통과.

const STAGE_SCENE := preload("res://scenes/stage/stage.tscn")
const BANDIT := preload("res://scenes/enemy/bandit.tscn")
const ASSASSIN := preload("res://scenes/enemy/assassin.tscn")
const MIMIC := preload("res://scenes/enemy/mimic.tscn")
const DRUM := preload("res://scenes/enemy/drum_yokai.tscn")

var stage: Stage
var player: Player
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
	player = stage.players[0]
	await _parry_then_kill()
	await _assassinate()
	await _get_hit()
	await _staff_alerts()
	await _iaido()
	await _mimic_and_drum()
	await _spikes()
	await _down_and_respawn()
	if not _failed:
		print("COMBAT OK")
		Sfx.quit_game(0)


# ---------------------------------------------------------------- 장면들

## 칼 뽑는 소리를 듣고 막기 → 패링 → 비틀거리는 적을 한 번에 벤다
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
	_key(KEY_J, true)
	await _frames(3)
	_key(KEY_J, false)
	await _frames(20)
	_check(b.state == Enemy.State.DEAD, "비틀거리는 적이 한 번에 죽지 않음")
	print("패링 후 처치: 됨")
	await _frames(30)


## 등 돌린 적에게 몰래 다가가 한 번에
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
	_key(KEY_J, true)
	await _frames(3)
	_key(KEY_J, false)
	_key(KEY_SHIFT, false)
	await _frames(15)
	_check(b.state == Enemy.State.DEAD, "암살이 되지 않음")
	_check(Game.assassinations == before + 1, "암살로 세지 않음")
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


## 길게 눌렀다 떼면 발도: 두 대짜리 산적이 한 번에
func _iaido() -> void:
	await _reset_player(Vector2i(10, 10), 1)
	var b := _spawn(BANDIT, Vector2i(14, 10), -1)
	b.patrol_range = 0.0
	b._alert(player.global_position + Vector2(-200, 0), player)  # 엉뚱한 곳을 쫓게
	_key(KEY_J, true)
	await _frames(40)
	_key(KEY_J, false)
	await _frames(30)
	_check(b.state == Enemy.State.DEAD, "발도로 산적이 죽지 않음 (체력 %d)" % b.hp)
	print("발도: 됨")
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
