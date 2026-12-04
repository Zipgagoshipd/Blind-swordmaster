extends Node
## 화면 확인용: 스테이지를 띄우고 정한 프레임에 화면을 PNG로 남긴다. (그래픽 드라이버가 있어야 함)
## 실행: godot --path . res://tests/screenshot.tscn -- out=폴더 shots=60,120 hold=D@30-200,SPACE@80-95 stage=0 at=70,19 boom=90
##   hold 는 "키@시작-끝" 목록 (물리 프레임 기준), at 은 시작 칸, boom 은 큰 소리를 낼 프레임
##   map=res://tests/arena.txt 로 다른 맵, enemy=b@14,10:-1 로 적을 세울 수 있다 (글자@칸:방향)
##   down=1@90 은 90프레임에 2P(1)를 쓰러뜨린다
##   kill=120 은 120프레임에 마당의 요괴를 (대왕 요괴까지) 모두 쓰러뜨린다
##   touch=1 은 휴대폰처럼 화면 단추를 띄운다
##   boss_down=1 은 이어하기처럼 대왕 요괴가 이미 쓰러진 채로 띄운다
##   scene=res://scenes/ui/ending.tscn 처럼 스테이지 말고 다른 장면을 띄울 수도 있다
##   이야기 장면은 scene=res://scenes/story/story.tscn story=epilogue advance=1.5 (글이 저절로 넘어가는 초)

const STAGE_SCENE := "res://scenes/stage/stage.tscn"

var _out := "user://shots"
var _shots: Array[int] = [60]
var _holds: Array[Dictionary] = []
var _frame := 0
var _at := Vector2i(-1, -1)
var _boom := -1
var _map := ""
var _enemies: Array[String] = []
var _downs: Array[Vector2i] = []   ## (플레이어 번호, 프레임)
var _scene := ""
var _kill := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"out":
				_out = kv[1]
			"shots":
				_shots.clear()
				for n in kv[1].split(","):
					_shots.append(int(n))
				_shots.sort()
			"hold":
				for item in kv[1].split(","):
					var parts := item.split("@")
					var span := parts[1].split("-")
					var code := OS.find_keycode_from_string(parts[0].replace("_", " "))
					if code == KEY_NONE:
						push_error("모르는 키 이름: " + parts[0])
					_holds.append({"key": code, "from": int(span[0]), "to": int(span[1])})
			"stage":
				Game.stage_index = int(kv[1])
			"at":
				var xy := kv[1].split(",")
				_at = Vector2i(int(xy[0]), int(xy[1]))
			"boom":
				_boom = int(kv[1])
			"map":
				_map = kv[1]
			"enemy":
				_enemies.assign(kv[1].split(";"))
			"scene":
				_scene = kv[1]
			"story":
				Game.story_part = kv[1]
			"advance":
				StoryPlayer.auto_advance = float(kv[1])
			"kill":
				_kill = int(kv[1])
			"boss_down":
				Game.boss_down = kv[1] == "1"
			"touch":
				Controls.touch_seen = kv[1] == "1"
				Controls.touch_last = Controls.touch_seen
			"down":
				for item in kv[1].split(","):
					var parts := item.split("@")
					_downs.append(Vector2i(int(parts[0]), int(parts[1])))
	DirAccess.make_dir_recursive_absolute(_out)
	# 띄운 장면이 다른 장면으로 넘어가면 (이야기가 끝나면) 여기서 끝낸다
	tree_exiting.connect(func() -> void: Sfx.quit_game())
	# 이 노드는 멈추지 않지만, 띄운 장면은 실제 게임처럼 일시정지에 멈춰야 한다
	if _scene != "":
		var scene: Node = load(_scene).instantiate()
		scene.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(scene)
		return
	var stage: Stage = load(STAGE_SCENE).instantiate()
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	if _map != "":
		var data := StageData.new()
		data.map_path = _map
		data.theme = "bamboo"
		stage.data = data
	add_child(stage)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2 and _at.x >= 0 and Stage.current:
		for p in Stage.current.players:
			p.global_position = Stage.current.map.cell_feet(_at)
		Stage.current.camera.snap_to_target()
	if _frame == 3 and Stage.current:
		for spec in _enemies:
			_spawn_enemy(spec)
	for d in _downs:
		if _frame == d.y and Stage.current and d.x < Stage.current.players.size():
			var p := Stage.current.players[d.x]
			p.invincible = 0.0
			p.hp = 1
			p.take_damage(1, p.global_position + Vector2(10, 0))
	if _frame == _kill and Stage.current:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Enemy:
				(e as Enemy).die(Stage.current.players[0], true)
	if _frame == _boom and SoundVision.current:
		SoundVision.current.big_sound(1.0, 2.5)
	for h in _holds:
		if _frame == h["from"]:
			_key(h["key"], true)
		elif _frame == h["to"]:
			_key(h["key"], false)


func _process(_delta: float) -> void:
	# 물리 프레임이 한 번에 여러 개 지나가도 놓치지 않게, 지난 것은 바로 찍는다
	if _shots.is_empty() or _shots[0] > _frame:
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/shot_%04d.png" % [_out, _shots[0]])
	_shots.remove_at(0)
	if _shots.is_empty():
		Sfx.quit_game()


## "b@14,10:-1" → 산적을 (14,10) 칸에 왼쪽을 보게
func _spawn_enemy(spec: String) -> void:
	var code := spec.substr(0, 1)
	var rest := spec.substr(2).split(":")
	var xy := rest[0].split(",")
	if not Stage.ENEMY_SCENES.has(code):
		return
	var e: Enemy = Stage.ENEMY_SCENES[code].instantiate()
	e.facing = int(rest[1]) if rest.size() > 1 else -1
	e.position = Stage.current.map.cell_feet(Vector2i(int(xy[0]), int(xy[1])))
	Stage.current.entities.add_child(e)


func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)
