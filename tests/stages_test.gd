extends Node
## 헤드리스 마당 점검: 새 판 → 네 마당을 차례로 열고 장승을 밟는다.
## 요괴가 남아 있으면 출구가 닫혀 있는지 보고, 다 쓰러뜨린 뒤 출구로 넘어간다.
## 종루에서는 범종 요괴와 싸워 쓰러뜨리고, 남은 요괴까지 쓰러뜨린 뒤 맑아진 종을 쳐서 끝 화면까지 간다.
## 실행: godot --headless --path . res://tests/stages_test.tscn
## 2인: godot --headless --path . res://tests/stages_test.tscn -- coop (첫 마당에서 2P 가 들어와 끝까지 같이 간다)
## 마지막 줄에 "STAGES OK" 가 찍히면 통과.

var _failed := false
var _coop := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	_coop = OS.get_cmdline_user_args().has("coop")
	# 장면이 바뀌어도 이 노드는 남도록 '지금 장면' 자리에서 비켜 선다
	get_tree().current_scene = null
	Game.new_game()
	for i in 3:
		await _wait_stage(i)
		await _second_player(i)
		await _walk_stage(i)
	await _wait_stage(3)
	await _second_player(3)
	_tower_lead()
	await _boss_fight()
	if not _failed:
		print("STAGES OK" + (" (2인)" if _coop else ""))
		Sfx.quit_game(0)


## 2인일 때: 첫 마당에서 숫자패드 Enter 로 2P 가 들어오고, 다음 마당부터는 같이 시작한다
func _second_player(index: int) -> void:
	if not _coop:
		return
	var stage := Game.stage
	if index == 0:
		_key(KEY_KP_ENTER, true)
		await _frames(3)
		_key(KEY_KP_ENTER, false)
		await _frames(10)
	_check(stage.players.size() == 2 and stage.players[1] is Miko, "%d번째 마당에 2P 가 없음" % (index + 1))
	print("  2P 함께: 됨")


func _wait_stage(index: int) -> void:
	var waited := 0
	while waited < 600:
		await _frames(1)
		waited += 1
		if Game.stage != null and is_instance_valid(Game.stage) and Game.stage.is_node_ready() \
				and Game.stage_index == index and Game.stage.map != null:
			break
	_check(Game.stage_index == index and Game.stage != null, "%d번째 마당이 열리지 않음" % (index + 1))
	await _frames(30)
	print("%d. %s: 열림" % [index + 1, Game.stage.data.theme])


## 장승을 차례로 밟고 출구로
func _walk_stage(index: int) -> void:
	var stage := Game.stage
	var p := stage.players[0]
	var digits := 0
	for e in stage.map.entities:
		if "123456789".contains(e["code"]):
			digits += 1
	var stones := 0
	for n in stage.entities.get_children():
		if n.name.begins_with("Stele"):
			stones += 1
	_check(stones == digits, "비석 수가 맵과 다름 (%d / %d)" % [stones, digits])
	_check(stage.backdrop.get_child_count() > 10, "배경 소품이 거의 없음")
	# 맵에 적힌 순서가 아니라 시작 쪽(목적지에서 먼 쪽)부터 밟는다. 2인일 때 앞선 쪽이 뒤로 끌려가지 않게.
	var order := stage.checkpoints.duplicate()
	order.sort_custom(func(a: Checkpoint, b: Checkpoint) -> bool:
		return a.global_position.distance_to(stage.goal_point) > b.global_position.distance_to(stage.goal_point))
	for cp: Checkpoint in order:
		p.teleport_to(cp.global_position)
		await _frames(20)
		_check(cp.active, "장승이 깨어나지 않음 (%d)" % cp.index)
		_check(stage.checkpoint_index == cp.index, "장승이 다시 시작할 자리가 되지 않음")
	print("  장승 %d개, 비석 %d개, 적 %d" % [stage.checkpoints.size(), stones, stage._alive.size()])
	var exits := stage.map.entities_with("X")
	_check(not exits.is_empty(), "출구가 없음")
	# 요괴가 남아 있으면 출구는 닫혀 있다
	var left := stage.remaining_enemies()
	_check(left > 0, "마당에 요괴가 없음")
	p.teleport_to(stage.map.cell_feet(exits[0]["cell"]))
	await _frames(10)
	_check(stage._leaving == 0.0, "요괴가 남았는데 출구로 넘어감")
	# 남은 요괴를 모두 쓰러뜨리면 열린다
	_kill_all(p)
	await _frames(10)
	_check(stage.remaining_enemies() == 0, "요괴를 다 쓰러뜨렸는데 남은 수가 0 이 아님")
	_check(stage._leaving > 0.0, "요괴를 다 쓰러뜨리고 출구에 닿았는데 넘어가지 않음")
	print("  요괴 %d 모두 쓰러뜨리고 출구: 됨" % left)


## 탑처럼 꺾여 오르는 마당: 같은 층에서 곧은 거리로는 가운데가 종에 가깝지만,
## 실제로는 위로 오르는 오른쪽 틈 곁이 앞이다 (2인일 때 앞사람을 고르는 기준)
func _tower_lead() -> void:
	var stage := Game.stage
	var by_gap := stage.map.cell_feet(Vector2i(39, 42))
	var middle := stage.map.cell_feet(Vector2i(24, 42))
	_check(middle.distance_to(stage.goal_point) < by_gap.distance_to(stage.goal_point), "탑 점검 자리가 맵과 맞지 않음")
	_check(stage.goal_steps_at(by_gap) < stage.goal_steps_at(middle), "탑에서 오르는 틈 곁을 앞으로 보지 않음")
	print("  탑에서 앞사람 고르기: 됨 (틈 곁 %.0f걸음, 가운데 %.0f걸음)" % [stage.goal_steps_at(by_gap), stage.goal_steps_at(middle)])


## 범종 요괴: 내려찍기를 피해 치고, 흔들기를 막아 세우고, 울음에 맞고, 쓰러뜨린 뒤 맑은 종을 친다.
func _boss_fight() -> void:
	var stage := Game.stage
	var boss := stage.boss
	_check(boss != null, "종루에 종이 없음")
	var p := stage.players[0]
	_check(boss.state == BellBoss.State.SLEEP, "종이 처음부터 깨어 있음")
	# 종루의 다른 요괴는 싸움에 끼지 않게 세워 둔다 (마지막 종 앞에서 쓰러뜨린다)
	for e in stage._alive.values():
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_DISABLED
	p.teleport_to(stage.map.cell_feet(Vector2i(14, 11)))
	await _frames(5)
	_check(boss.state != BellBoss.State.SLEEP, "종루에 올랐는데 종이 깨지 않음")
	var want_hp := boss.base_hp + (boss.coop_bonus_hp if _coop else 0)
	_check(boss.max_hp == want_hp, "종 체력이 사람 수와 맞지 않음 (%d / %d)" % [boss.max_hp, want_hp])
	await _frames(20)

	# 1) 내려찍기: 옆에 떨어진 종을 친다
	boss._target = p.global_position + Vector2(40, 0)
	boss._move = BellBoss.Move.DROP
	boss._set_state(BellBoss.State.SLIDE)
	await _until(func() -> bool: return boss.state == BellBoss.State.DOWN, 300)
	_check(boss.state == BellBoss.State.DOWN, "종이 내려앉지 않음")
	_check(p.hp == p.max_hp, "옆에 있었는데 종에 맞음")
	p.facing = 1
	var before := boss.hp
	await _slash_until_rise(boss)
	_check(boss.hp < before, "내려앉은 종이 맞지 않음")
	print("  내려찍기 피하고 치기: 됨 (%d → %d)" % [before, boss.hp])
	await _until(func() -> bool: return boss.state == BellBoss.State.IDLE, 200)

	# 2) 흔들기: 다가오는 종을 때맞춰 막으면 종이 떨어진다
	p.teleport_to(stage.map.cell_feet(Vector2i(14, 11)))
	p.invincible = 0.0
	await _frames(5)
	p.facing = 1
	boss._target = p.global_position + Vector2(-10, 0)
	boss._move = BellBoss.Move.SWING
	boss._set_state(BellBoss.State.SLIDE)
	var pressed := false
	for i in 400:
		await _frames(1)
		if boss.state == BellBoss.State.SWEEP and not pressed:
			var r := boss.hurt_rect().grow(40.0)
			if r.intersects(p.hurt_rect()):
				p.facing = 1 if boss.center().x > p.global_position.x else -1
				_key(KEY_K, true)
				pressed = true
		if boss.state == BellBoss.State.DROP or boss.state == BellBoss.State.DOWN or boss.state == BellBoss.State.BACK:
			break
	_key(KEY_K, false)
	await _until(func() -> bool: return boss.state != BellBoss.State.DROP, 120)
	_check(boss.state == BellBoss.State.DOWN, "흔들리는 종을 막아 세우지 못함 (상태 %d)" % boss.state)
	print("  흔들기 막아 세우기: 됨")
	await _slash_until_rise(boss)
	await _until(func() -> bool: return boss.state == BellBoss.State.IDLE, 200)

	# 3) 울음: 바닥을 타고 오는 충격에 맞는다
	p.invincible = 0.0
	var hp := p.hp
	boss._set_state(BellBoss.State.CHARGE)
	await _until(func() -> bool: return p.hp < hp, 240)
	_check(p.hp < hp, "울음의 충격에 맞지 않음")
	_check(boss.phase == 2 or boss.hp * 2 > boss.max_hp, "체력이 절반인데 둘째 국면이 아님")
	print("  울음 충격: 됨")

	# 4) 마무리: 체력 1 로 두고 내려앉힌 뒤 친다
	p.heal_full()
	await _frames(70)
	boss.hp = 1
	boss._target = p.global_position + Vector2(40, 0)
	boss._move = BellBoss.Move.DROP
	boss._set_state(BellBoss.State.SLIDE)
	await _until(func() -> bool: return boss.state == BellBoss.State.DOWN, 300)
	p.facing = 1 if boss.center().x > p.global_position.x else -1
	await _slash_until_rise(boss)
	_check(boss.state == BellBoss.State.BROKEN, "범종 요괴가 쓰러지지 않음")
	print("  범종 요괴 쓰러뜨림: 됨")
	await _until(func() -> bool: return boss.state == BellBoss.State.CLEANSED, 400)
	_check(boss.state == BellBoss.State.CLEANSED, "종이 맑아지지 않음")

	# 5) 요괴가 남아 있으면 맑은 종도 울리지 않는다
	_check(stage.remaining_enemies() > 0, "종루에 남은 요괴가 없음")
	await _hit_bell(boss, p)
	await _frames(30)
	_check(boss.state == BellBoss.State.CLEANSED, "요괴가 남았는데 맑은 종이 울림 (상태 %d)" % boss.state)
	print("  요괴가 남으면 종이 울리지 않음: 됨")
	# 6) 남은 요괴를 쓰러뜨리고 맑은 종을 친다 → 울림이 가라앉으면 끝 화면
	for e in stage._alive.values():
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_INHERIT
	_kill_all(p)
	await _frames(10)
	_check(stage.remaining_enemies() == 0, "종루의 요괴를 다 쓰러뜨렸는데 남은 수가 0 이 아님")
	await _hit_bell(boss, p)
	await _until(func() -> bool: return boss.state == BellBoss.State.RUNG, 120)
	_check(boss.state == BellBoss.State.RUNG, "맑은 종이 울리지 않음 (상태 %d)" % boss.state)
	print("  마지막 종: 됨")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == "Ending", 1500)
	_check(get_tree().current_scene.name == "Ending", "끝 화면으로 가지 않음")
	print("  끝 화면: 됨")
	await _frames(200)
	_key(KEY_ENTER, true)
	await _frames(2)
	_key(KEY_ENTER, false)
	await _frames(30)
	_check(get_tree().current_scene.name != "Ending", "끝 화면에서 처음으로 돌아가지 않음")


## 맑은 종 곁에서 뛰어올라 벤다
func _hit_bell(boss: BellBoss, p: Player) -> void:
	p.teleport_to(Vector2(boss.center().x - 14.0, Game.stage.map.cell_feet(Vector2i(14, 11)).y))
	p.facing = 1
	await _frames(5)
	_key(KEY_SPACE, true)
	await _frames(14)
	_key(KEY_J, true)
	await _frames(3)
	_key(KEY_J, false)
	_key(KEY_SPACE, false)


## 마당에 남은 요괴를 모두 쓰러뜨린다
func _kill_all(p: Player) -> void:
	for e in Game.stage._alive.values():
		if is_instance_valid(e) and e.state != Enemy.State.DEAD:
			e.die(p, true)


## 종이 다시 올라가기 전까지 연달아 벤다
func _slash_until_rise(boss: BellBoss) -> void:
	for i in 12:
		if boss.state != BellBoss.State.DOWN:
			return
		_key(KEY_J, true)
		await _frames(3)
		_key(KEY_J, false)
		await _frames(17)


# ---------------------------------------------------------------- 도우미

func _until(cond: Callable, limit: int) -> void:
	for i in limit:
		if cond.call():
			return
		await _frames(1)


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
	push_error("STAGES FAIL: " + msg)
	Sfx.quit_game(1)
