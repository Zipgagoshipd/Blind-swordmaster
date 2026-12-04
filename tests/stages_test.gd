extends Node
## 헤드리스 마당 점검: 새 판 → 다섯 마당을 차례로 열고 장승을 밟는다.
## 요괴가 남아 있으면 출구가 닫혀 있는지 보고, 다 쓰러뜨린 뒤 출구로 넘어간다.
## 마지막 마을 뜰에서는 대왕 요괴와 싸워 쓰러뜨리고, 이어하기로 다시 열어도 쓰러진 채인지 본 뒤,
## 남은 요괴까지 쓰러뜨리고 정수를 마셔 끝 화면까지 간다.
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
	for i in 4:
		await _wait_stage(i)
		await _second_player(i)
		if i == 3:
			_tower_lead()
		await _walk_stage(i)
	await _wait_stage(4)
	await _second_player(4)
	await _boss_stage()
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


## 탑처럼 꺾여 오르는 마당: 꼭대기 바로 아래 층에서 곧은 거리로는 오른쪽 끝이 출구에 가깝지만,
## 실제로는 위로 오르는 왼쪽 틈 곁이 앞이다 (2인일 때 앞사람을 고르는 기준)
func _tower_lead() -> void:
	var stage := Game.stage
	var by_gap := stage.map.cell_feet(Vector2i(10, 11))
	var far_side := stage.map.cell_feet(Vector2i(36, 11))
	_check(far_side.distance_to(stage.goal_point) < by_gap.distance_to(stage.goal_point), "탑 점검 자리가 맵과 맞지 않음")
	_check(stage.goal_steps_at(by_gap) < stage.goal_steps_at(far_side), "탑에서 오르는 틈 곁을 앞으로 보지 않음")
	print("  탑에서 앞사람 고르기: 됨 (틈 곁 %.0f걸음, 오른쪽 끝 %.0f걸음)" % [stage.goal_steps_at(by_gap), stage.goal_steps_at(far_side)])


## 마지막 마당: 장승을 밟고 궁 뜰로. 대왕 요괴와 싸워 쓰러뜨리고, 남은 요괴까지 쓰러뜨린 뒤 정수를 마신다.
func _boss_stage() -> void:
	var stage := Game.stage
	var p := stage.players[0]
	var boss := stage.boss
	_check(boss != null, "마지막 마당에 대왕 요괴가 없음")
	_check(boss.act == DaewangBoss.Act.SLEEP, "대왕 요괴가 처음부터 깨어 있음")
	_check(stage.remaining_enemies() == stage._alive.size() + 1, "대왕 요괴가 남은 요괴 수에 들지 않음")
	for cp: Checkpoint in stage.checkpoints:
		p.teleport_to(cp.global_position)
		await _frames(20)
		_check(cp.active, "장승이 깨어나지 않음 (%d)" % cp.index)
	print("  장승 %d개, 적 %d" % [stage.checkpoints.size(), stage._alive.size()])
	# 마당의 다른 요괴는 싸움에 끼지 않게 세워 둔다 (정수 앞에서 쓰러뜨린다)
	for e in stage._alive.values():
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_DISABLED

	# 1) 뜰에 들어서면 호령하고 호위 둘을 부른다
	_stand(boss, -110.0)
	await _frames(5)
	_check(boss.act != DaewangBoss.Act.SLEEP, "뜰에 들어섰는데 대왕 요괴가 깨어나지 않음")
	var want_hp := boss.base_hp + (boss.coop_bonus_hp if _coop else 0)
	_check(boss.max_hp == want_hp, "대왕 요괴 체력이 사람 수와 맞지 않음 (%d / %d)" % [boss.max_hp, want_hp])
	await _until(func() -> bool: return boss.act == DaewangBoss.Act.CHASE, 200)
	_check(boss._alive_guards() == 2, "호위를 둘 부르지 않음 (%d)" % boss._alive_guards())
	_check(stage.remaining_enemies() == stage._alive.size() + 1, "불려 온 호위가 남은 요괴 수에 들어감")
	print("  깨어나 호위 둘 부르기: 됨")
	_kill_guards(boss, p)
	await _frames(5)

	# 2) 휘두르기: 칼 뽑는 소리 뒤 때맞춰 막으면 크게 비틀거리고, 그동안은 두 배로 아프다
	await _fresh(boss, p, -40.0)
	boss.start_move(DaewangBoss.Move.SWEEP)
	var pressed := false
	for i in 200:
		await _frames(1)
		if boss.act == DaewangBoss.Act.SWEEP_WIND and not pressed and boss._t >= boss._len - 0.1:
			p.facing = 1 if boss.global_position.x > p.global_position.x else -1
			_key(KEY_K, true)
			pressed = true
		if boss.act == DaewangBoss.Act.STAGGER:
			break
	_key(KEY_K, false)
	_check(boss.act == DaewangBoss.Act.STAGGER, "휘두르기를 받아쳤는데 비틀거리지 않음 (동작 %d)" % boss.act)
	_check(p.hp == p.max_hp, "받아쳤는데 맞음")
	await _frames(8)
	p.teleport_to(Vector2(boss.global_position.x - 24.0, boss.floor_y))
	p.facing = 1
	await _frames(2)
	var before := boss.hp
	await _slash(1)
	_check(before - boss.hp == 2, "비틀거리는 대왕 요괴가 두 배로 아프지 않음 (%d)" % (before - boss.hp))
	print("  휘두르기 받아치고 두 배로 베기: 됨 (%d → %d)" % [before, boss.hp])

	# 3) 돌진: 막지 않고 서 있으면 찔린다
	await _fresh(boss, p, -100.0)
	boss.start_move(DaewangBoss.Move.DASH)
	await _until(func() -> bool: return p.hp < p.max_hp, 150)
	_check(p.hp == p.max_hp - 1, "돌진에 맞지 않음 (%d)" % p.hp)
	print("  돌진: 됨")

	# 4) 내려찍기: 뛰어오른 사이 비켜서면 내려찍기는 피하고, 바닥을 타고 오는 땅울림에 맞는다
	await _fresh(boss, p, -90.0)
	boss.start_move(DaewangBoss.Move.LEAP)
	await _until(func() -> bool: return boss.act == DaewangBoss.Act.LEAP, 120)
	_check(boss.act == DaewangBoss.Act.LEAP, "대왕 요괴가 뛰어오르지 않음")
	_stand(boss, -150.0)
	await _until(func() -> bool: return boss.act == DaewangBoss.Act.SLAM, 120)
	_check(boss.act == DaewangBoss.Act.SLAM, "대왕 요괴가 내려찍지 않음")
	_check(p.hp == p.max_hp, "비켜섰는데 내려찍기에 맞음")
	await _until(func() -> bool: return p.hp < p.max_hp, 120)
	_check(p.hp == p.max_hp - 1, "땅울림에 맞지 않음 (%d)" % p.hp)
	print("  내려찍기와 땅울림: 됨")

	# 5) 화살비: 가만히 서 있으면 바람 소리가 난 자리에 화살이 꽂힌다
	await _fresh(boss, p, -120.0)
	boss.start_move(DaewangBoss.Move.VOLLEY)
	await _until(func() -> bool: return p.hp < p.max_hp, 200)
	_check(p.hp < p.max_hp, "화살비에 맞지 않음")
	print("  화살비: 됨")

	# 6) 체력이 절반 아래로 내려가면 둘째 국면: 호령하고 호위를 다시 부른다
	await _fresh(boss, p, -30.0)
	boss.hp = boss.max_hp / 2 + 1
	p.facing = 1
	await _slash(1)
	_check(boss.phase == 2, "체력이 절반 아래인데 둘째 국면이 아님 (%d / %d)" % [boss.hp, boss.max_hp])
	await _until(func() -> bool: return boss.act == DaewangBoss.Act.SUMMON, 200)
	await _until(func() -> bool: return boss.act == DaewangBoss.Act.CHASE, 200)
	_check(boss._alive_guards() >= 1, "둘째 국면에서 호위를 부르지 않음")
	print("  둘째 국면 호령과 호위: 됨")

	# 7) 마무리: 쓰러지면 호위도 함께 쓰러지고, 조금 뒤 정수가 드러난다
	await _fresh(boss, p, -30.0)
	boss.hp = 1
	p.facing = 1
	await _slash(1)
	_check(boss.act == DaewangBoss.Act.DEAD, "대왕 요괴가 쓰러지지 않음")
	_check(boss._alive_guards() == 0, "대왕 요괴가 쓰러졌는데 호위가 남음")
	_check(boss.is_in_group("enemies") == false, "쓰러진 대왕 요괴가 아직 칼에 맞음")
	await _until(func() -> bool: return boss.essence != null, 300)
	_check(boss.essence != null, "정수가 드러나지 않음")
	print("  대왕 요괴 쓰러뜨림: 됨")
	await _frames(90)

	# 8) 요괴가 남아 있으면 정수에 손이 닿지 않는다
	var essence := boss.essence
	p.teleport_to(Vector2(boss.global_position.x - 14.0, boss.floor_y))
	p.facing = 1
	await _frames(5)
	_check(stage.remaining_enemies() > 0, "마지막 마당에 남은 요괴가 없음")
	await _tap(KEY_E)
	_check(not essence.asking, "요괴가 남았는데 정수를 마시겠냐고 물음")
	print("  요괴가 남으면 정수에 손이 닿지 않음: 됨")

	# 8-1) 요괴 둘을 더 쓰러뜨리고 앱을 껐다 켠 것처럼 이어하면: 쓰러뜨린 것은 그대로 쓰러져 있다
	var gone: Array[int] = []
	for id in stage._alive.keys():
		if gone.size() < 2:
			gone.append(id)
	for id in gone:
		(stage._alive[id] as Enemy).die(p, true)
	await _frames(5)
	var left := stage.remaining_enemies()
	var saved := Game.read_save()
	_check(bool(saved.get("boss_down", false)), "대왕 요괴를 쓰러뜨렸는데 저장되지 않음")
	_check((saved.get("killed", []) as Array).size() == gone.size(), "쓰러뜨린 요괴가 저장되지 않음")
	Game.continue_game()
	await _wait_new_stage(stage)
	stage = Game.stage
	boss = stage.boss
	p = stage.players[0]
	for e in stage._alive.values():
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_DISABLED
	_check(boss.act == DaewangBoss.Act.DEAD and not boss.is_in_group("enemies"), "이어했더니 쓰러뜨린 대왕 요괴가 다시 섬")
	_check(not boss.bar_visible(), "이어했더니 쓰러진 대왕 요괴의 체력 막대가 보임")
	_check(stage.remaining_enemies() == left, "이어했더니 남은 요괴 수가 다름 (%d / %d)" % [stage.remaining_enemies(), left])
	for id in gone:
		_check(not stage._alive.has(id), "이어했더니 쓰러뜨린 요괴가 다시 섬 (%d번)" % id)
	await _until(func() -> bool: return boss.essence != null, 30)
	_check(boss.essence != null, "이어했더니 정수가 드러나지 않음")
	essence = boss.essence
	await _frames(90)   # 정수가 다 드러나야 손이 닿는다
	p.teleport_to(Vector2(boss.global_position.x - 14.0, boss.floor_y))
	p.facing = 1
	await _frames(5)
	print("  이어해도 쓰러뜨린 대왕 요괴와 요괴는 그대로: 됨")

	# 9) 남은 요괴를 쓰러뜨리고: 상호작용 키 → 물음 → 한 번 더 → 마신다 → 끝 이야기 → 끝 화면
	for e in stage._alive.values():
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_INHERIT
	_kill_all(p)
	await _frames(10)
	_check(stage.remaining_enemies() == 0, "요괴를 다 쓰러뜨렸는데 남은 수가 0 이 아님")
	await _tap(KEY_E)
	_check(essence.asking, "상호작용 키를 눌렀는데 정수를 마시겠냐고 묻지 않음")
	await _tap(KEY_E)
	_check(essence.drunk and stage.is_leaving(), "한 번 더 눌렀는데 정수를 마시지 않음")
	print("  정수를 마심: 됨")
	var story: Node = await _wait_scene("Story", 400)
	_check(story != null and story.part == "epilogue", "정수를 마셨는데 끝 이야기가 아님")
	StoryPlayer.auto_advance = 0.05
	Engine.time_scale = 8.0
	var ending: Node = await _wait_scene("Ending", 4000)
	Engine.time_scale = 1.0
	_check(ending != null, "끝 이야기 뒤에 끝 화면으로 가지 않음")
	print("  끝 이야기와 끝 화면: 됨")
	await _frames(200)
	_key(KEY_ENTER, true)
	await _frames(2)
	_key(KEY_ENTER, false)
	await _frames(30)
	_check(get_tree().current_scene.name != "Ending", "끝 화면에서 처음으로 돌아가지 않음")


## 대왕 요괴에게서 dx 만큼 떨어진 뜰 바닥에 선다. 2P 는 1P 바로 뒤에 (1P 가 늘 더 가깝게).
func _stand(boss: DaewangBoss, dx: float) -> void:
	var stage := Game.stage
	var x := clampf(boss.global_position.x + dx, boss.arena_left + 12.0, boss.arena_right - 12.0)
	stage.players[0].teleport_to(Vector2(x, boss.floor_y))
	stage.players[0].facing = 1 if boss.global_position.x > x else -1
	if stage.players.size() > 1:
		stage.players[1].teleport_to(Vector2(x - 16.0 * signf(boss.global_position.x - x), boss.floor_y))


## 다음 점검 전: 대왕 요괴가 쫓기로 돌아오기를 기다렸다가 스스로 수를 고르지 못하게 하고, 사람은 다시 기운을 차린다
func _fresh(boss: DaewangBoss, p: Player, dx: float) -> void:
	await _until(func() -> bool: return boss.act == DaewangBoss.Act.CHASE, 300)
	boss._move_cd = 99.0
	_stand(boss, dx)
	for q in Game.stage.players:
		q.heal_full()
		q.invincible = 0.0
	await _frames(3)
	_check(boss.act == DaewangBoss.Act.CHASE, "대왕 요괴가 쉬지 않음 (동작 %d)" % boss.act)
	_check(p.hp == p.max_hp, "기운을 되찾지 못함")


func _kill_guards(boss: DaewangBoss, p: Player) -> void:
	for g in boss._guards:
		if is_instance_valid(g) and g.state != Enemy.State.DEAD:
			g.die(p, true)


func _slash(times: int) -> void:
	for i in times:
		_key(KEY_J, true)
		await _frames(3)
		_key(KEY_J, false)
		await _frames(17)


func _tap(keycode: Key) -> void:
	_key(keycode, true)
	await _frames(3)
	_key(keycode, false)
	await _frames(3)


## 이어하기로 같은 마당을 다시 열었을 때: 새 마당이 다 설 때까지
func _wait_new_stage(old: Stage) -> void:
	for i in 600:
		await _frames(1)
		var s := Game.stage
		if s != null and is_instance_valid(s) and s != old and s.is_node_ready() and s.map != null:
			await _frames(10)
			return
	_check(false, "이어하기로 마당이 다시 열리지 않음")


func _wait_scene(scene_name: String, limit: int) -> Node:
	for i in limit:
		await _frames(1)
		var s := get_tree().current_scene
		if s != null and s.name == scene_name and s.is_node_ready():
			return s
	return null


## 마당에 남은 요괴를 모두 쓰러뜨린다
func _kill_all(p: Player) -> void:
	for e in Game.stage._alive.values():
		if is_instance_valid(e) and e.state != Enemy.State.DEAD:
			e.die(p, true)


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
