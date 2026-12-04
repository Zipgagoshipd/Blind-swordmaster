extends Node
## 헤드리스 성능 점검: 마당마다 장승 앞에서, 마지막 마당은 대왕 요괴와 싸우는 뜰에서도 걸으며 지팡이를 쉬지 않고 두드리고,
## 게임 코드가 한 프레임에 쓰는 시간을 직접 잰다. 가장 먼저 도는 노드와 가장 나중에 도는 노드를 하나씩 두고
## 그 사이 시간을 physics 와 process 따로 적는다. 가상 머신이 CPU 를 잠깐 가져가면 어느 프레임이든 튈 수 있어
## 가장 긴 값 대신 상위 1% 값으로 판단한다. 그리기 비용은 빠지므로 CPU 쪽 여유만 본다. 60fps 한 프레임은 16.6ms.
## 실행: godot --headless --path . res://tests/perf_test.tscn
## 마지막 줄에 "PERF OK" 가 찍히면 통과.

const SECONDS := 8.0
const SETTLE_FRAMES := 60
const PHYS_P99_MS := 5.0     ## 적, 주인공, 함정, 충돌 처리
const PROC_P99_MS := 3.0     ## 소리 시야, 그림, 화면 효과


## 프레임 앞뒤에 시각을 찍는 노드
class Stamp extends Node:
	var last := false
	var log: Dictionary

	func _init(is_last: bool, into: Dictionary) -> void:
		last = is_last
		log = into
		var prio := 1000000 if is_last else -1000000
		process_priority = prio
		process_physics_priority = prio

	func _physics_process(_delta: float) -> void:
		_mark("phys")

	func _process(_delta: float) -> void:
		_mark("proc")

	func _mark(kind: String) -> void:
		var now := Time.get_ticks_usec()
		if not last:
			log[kind + "_start"] = now
		elif log.has(kind + "_start"):
			(log[kind] as Array).append((now - int(log[kind + "_start"])) / 1000.0)


var _failed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	for i in Game.STAGES.size():
		Game.start_stage(i, -1)
		await _wait_stage(i)
		await _measure(i, false)
		if Game.stage.boss != null:
			await _measure(i, true)
	Game.delete_save()
	if not _failed:
		print("PERF OK")
		Sfx.quit_game(0)


func _measure(index: int, boss_fight: bool) -> void:
	var stage := Game.stage
	var p := stage.players[0]
	var label := stage.data.theme
	if boss_fight:
		# 궁 뜰에 들어서면 대왕 요괴가 깨어나 호위를 부르고 싸운다
		p.teleport_to(Vector2(stage.boss.arena_left + 80.0, stage.boss.floor_y))
		label += " (대왕 요괴와 싸움)"
	elif not stage.checkpoints.is_empty():
		p.teleport_to(stage.checkpoints[0].global_position)
	p.invincible = 999.0
	await _frames(SETTLE_FRAMES)
	if boss_fight:
		_check(stage.boss.act != DaewangBoss.Act.SLEEP, "대왕 요괴가 깨어나지 않음")
	var log := {"phys": [], "proc": []}
	var first := Stamp.new(false, log)
	var last := Stamp.new(true, log)
	stage.add_child(first)
	stage.add_child(last)
	var most_waves := 0
	for f in int(SECONDS * 60.0):
		# 0.4초마다 지팡이, 1초마다 걷는 방향을 바꾼다
		_key(KEY_L, f % 24 < 2)
		_key(KEY_D, (f / 60) % 2 == 0)
		_key(KEY_A, (f / 60) % 2 == 1)
		await get_tree().physics_frame
		most_waves = maxi(most_waves, stage.vision.waves.size())
	_key(KEY_L, false)
	_key(KEY_D, false)
	_key(KEY_A, false)
	first.queue_free()
	last.queue_free()
	var phys := _stats(log["phys"])
	var proc := _stats(log["proc"])
	print("%d. %s: physics 가운데 %.2fms 상위1%% %.2fms 최대 %.2fms / process 가운데 %.2fms 상위1%% %.2fms 최대 %.2fms / 음파 최대 %d개" \
			% [index + 1, label, phys[0], phys[1], phys[2], proc[0], proc[1], proc[2], most_waves])
	_check(phys[1] < PHYS_P99_MS, "%s physics 상위 1%% %.2fms 가 너무 큼" % [label, phys[1]])
	_check(proc[1] < PROC_P99_MS, "%s process 상위 1%% %.2fms 가 너무 큼" % [label, proc[1]])


## [가운데 값, 상위 1%, 최댓값]
func _stats(samples: Array) -> Array[float]:
	_check(samples.size() > 100, "프레임 기록이 너무 적음 (%d)" % samples.size())
	if samples.is_empty():
		return [0.0, 0.0, 0.0]
	samples.sort()
	var n := samples.size()
	return [float(samples[n / 2]), float(samples[mini(n - 1, int(n * 0.99))]), float(samples[n - 1])]


func _wait_stage(index: int) -> void:
	for i in 600:
		await _frames(1)
		if Game.stage != null and is_instance_valid(Game.stage) and Game.stage.is_node_ready() \
				and Game.stage_index == index and Game.stage.map != null:
			break
	_check(Game.stage != null and Game.stage_index == index, "%d번째 마당이 열리지 않음" % (index + 1))
	await _frames(30)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(keycode: Key, pressed: bool) -> void:
	if Input.is_physical_key_pressed(keycode) == pressed:
		return
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _check(ok: bool, msg: String) -> void:
	if ok or _failed:
		return
	_failed = true
	push_error("PERF FAIL: " + msg)
	Sfx.quit_game(1)
