class_name Stage
extends Node2D
## 스테이지 한 판: 맵을 읽어 지형을 만들고 플레이어와 적, 장승, 환경 소리를 세운다.
## 모두 쓰러지면 마지막 장승에서 다시 시작한다. 죽인 적은 되살아나지 않는다.
## 출구(솟대)에 닿으면 다음 마당으로. 마지막 마당에서는 대왕 요괴를 쓰러뜨리고 그 정수를 마시면 끝난다.

signal respawned   ## 모두 쓰러졌다가 장승 앞에서 다시 일어났다 (보스가 처음 상태로 돌아간다)

const TILE := LevelMap.TILE
const SWORDSMAN_SCENE := preload("res://scenes/player/swordsman.tscn")
const MIKO_SCENE := preload("res://scenes/player/miko.tscn")
const STELE := preload("res://assets/sprites/stele.png")

## 맵 글자 → 환경 소리 종류
const AMBIENT_CODES := {"w": "chime", "o": "drip", "s": "stream", "t": "thunder"}

## 맵 글자 → 적. 대문자로 적으면 2인 협동일 때만 나온다.
const ENEMY_SCENES := {
	"b": preload("res://scenes/enemy/bandit.tscn"),
	"a": preload("res://scenes/enemy/assassin.tscn"),
	"m": preload("res://scenes/enemy/mimic.tscn"),
	"d": preload("res://scenes/enemy/drum_yokai.tscn"),
	"g": preload("res://scenes/enemy/dokkaebi.tscn"),
	"h": preload("res://scenes/enemy/wraith.tscn"),
	"f": preload("res://scenes/enemy/fox.tscn"),
	"r": preload("res://scenes/enemy/spider.tscn"),
	"u": preload("res://scenes/enemy/burrower.tscn"),
	"k": preload("res://scenes/enemy/royal_guard.tscn"),
}
const BOSS_SCENE := preload("res://scenes/boss/daewang.tscn")

const STELE_CODES := "123456789"   ## 맵의 숫자 자리에는 옛 비석이 선다
const RESPAWN_DELAY := 1.8
const LEAVE_TIME := 1.1         ## 출구에 닿은 뒤 화면이 어두워지는 시간
const ENDING_TIME := 2.4        ## 정수를 마신 뒤 화면이 하얗게 밝아지는 시간
const ENDING_FADE := Color(0.96, 0.95, 0.9)
const RAIN_AMBIENT := 0.05      ## 비 오는 날 늘 보이는 윤곽 밝기
const RAIN_MASKING := 0.75      ## 빗소리가 적 발소리를 덮는 정도
const REVIVE_TIME := 1.5        ## 동료 곁에서 막기를 누르고 있어야 하는 시간
const REVIVE_RANGE := 30.0
const APART_X := 260.0          ## 둘이 이보다 멀어지면 뒤처진 쪽을 데려온다 (화면 안에 둘 다 들어오게)
const APART_Y := 140.0

static var current: Stage

@export var data: StageData

var map: LevelMap
var players: Array[Player] = []
var start_cell := Vector2i.ZERO
var spike_cells := {}
var checkpoints: Array[Checkpoint] = []
var checkpoint_index := -1
var respawn_point := Vector2.ZERO
var goal_point := Vector2.ZERO  ## 스테이지의 목적지 (출구 X, 없으면 맵 오른쪽 끝)
var _goal_steps := PackedInt32Array()  ## 칸마다 목적지까지 빈 칸을 따라가는 걸음 수 (-1 은 못 감)
var killed := {}                ## 죽인 적의 spawn_id
var keeps_record := false       ## 게임 흐름으로 연 마당이면 쓰러뜨린 요괴를 이어하기 저장에 남긴다 (점검용 마당은 아님)
var _alive := {}                ## spawn_id → 살아 있는 적
var boss: DaewangBoss
var pause_menu: PauseMenu
var _respawn_timer := 0.0
var _fade_in := 0.0
var _leaving := 0.0
var _ending := 0.0              ## 정수를 마시고 하얗게 밝아지는 중 (남은 시간)

@onready var far: FarLayers = $Far
@onready var backdrop: Node2D = $Backdrop
@onready var terrain: InkTerrain = $Terrain
@onready var collision: StaticBody2D = $Collision
@onready var platform_body: StaticBody2D = $PlatformBody
@onready var entities: Node2D = $Entities
@onready var players_root: Node2D = $Players
@onready var vision: SoundVision = $Vision
@onready var effects: Node2D = $Effects
@onready var hud: Hud = $HudLayer/Hud
@onready var camera: GameCamera = $Camera


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	if data == null:
		data = Game.current_stage_data()
		keeps_record = true
	map = LevelMap.load_file(data.map_path)
	if map == null:
		return
	vision.setup(map)
	_build_level()
	_spawn_ambient()
	_spawn_spikes()
	_spawn_steles()
	_spawn_exit()
	_spawn_checkpoints()
	_spawn_players()
	_restore_kills()
	_spawn_enemies()
	_spawn_boss()
	_setup_weather()
	_setup_pause()
	add_child(PostFx.new())
	camera.setup(self, map)
	Controls.join_requested.connect(_on_join_requested)
	Controls.show_cursor(false)
	Game.on_stage_ready(self)
	# 어둠 속에서 천천히 밝아진다
	hud.fade = 1.0
	_fade_in = 0.9


func _build_level() -> void:
	terrain.setup(map, data.theme)
	LevelBuilder.build_collision(collision, map)
	LevelBuilder.build_platforms(platform_body, map)
	LevelBuilder.place_props(backdrop, map, data.theme)
	var starts := map.entities_with("P")
	if not starts.is_empty():
		start_cell = starts[0]["cell"]
	respawn_point = map.cell_feet(start_cell)
	far.setup(data.theme, respawn_point + Vector2(0.0, camera.vertical_offset))
	var goals := map.entities_with("X")
	if goals.is_empty():
		goals = map.entities_with("@")
	if goals.is_empty():
		goal_point = Vector2(map.pixel_size().x, respawn_point.y)
	else:
		goal_point = map.cell_feet(goals[0]["cell"])
	_measure_goal_steps()


## 목적지에서 빈 칸을 따라 퍼져 나가며 걸음 수를 적는다. 길이 꺾이는 마당에서도 누가 앞섰는지 알 수 있다.
func _measure_goal_steps() -> void:
	_goal_steps.resize(map.width * map.height)
	_goal_steps.fill(-1)
	var start := map.cell_of(goal_point + Vector2(0.0, -4.0))
	start.x = clampi(start.x, 0, map.width - 1)
	start.y = clampi(start.y, 0, map.height - 1)
	if map.is_solid(start.x, start.y):
		return
	_goal_steps[start.y * map.width + start.x] = 0
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var steps := _goal_steps[c.y * map.width + c.x] + 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not map.in_bounds(n) or map.is_solid(n.x, n.y) or _goal_steps[n.y * map.width + n.x] >= 0:
				continue
			_goal_steps[n.y * map.width + n.x] = steps
			queue.append(n)


## 풍경, 물방울, 개울, 천둥
func _spawn_ambient() -> void:
	for e in map.entities:
		var code: String = e["code"]
		if not AMBIENT_CODES.has(code):
			continue
		var em := AmbientEmitter.new()
		em.kind = AMBIENT_CODES[code]
		em.position = map.cell_center(e["cell"])
		entities.add_child(em)


## 숨은 가시: 땅에는 그리지 않고, 지팡이·방울 소리가 닿을 때만 잔상으로 보인다.
func _spawn_spikes() -> void:
	for c in map.spikes:
		spike_cells[c] = true
		var sp := SpikeTrap.new()
		sp.cell = c
		sp.position = map.cell_center(c)
		entities.add_child(sp)


## 옛 비석 (맵의 숫자 1~9). 지형처럼 소리가 닿을 때만 보인다.
func _spawn_steles() -> void:
	for e in map.entities:
		if not STELE_CODES.contains(e["code"]):
			continue
		var stone := Sprite2D.new()
		stone.name = "Stele"
		stone.texture = STELE
		stone.offset = Vector2(0, -14)
		stone.position = map.cell_feet(e["cell"])
		entities.add_child(stone, true)


## 출구 솟대
func _spawn_exit() -> void:
	for e in map.entities_with("X"):
		var gate := ExitGate.new()
		gate.position = map.cell_feet(e["cell"])
		entities.add_child(gate)


## 대왕 요괴 (맵의 @ 가 서서 기다리는 자리)
func _spawn_boss() -> void:
	var spots := map.entities_with("@")
	if spots.is_empty():
		return
	boss = BOSS_SCENE.instantiate()
	boss.position = map.cell_feet(spots[0]["cell"])
	entities.add_child(boss)
	if keeps_record and Game.boss_down:
		boss.lie_defeated()


## 비나 바람에 떠도는 것들, 바탕 소리
func _setup_weather() -> void:
	if data.bed_sound != "":
		add_child(Sfx.make_bed(data.bed_sound, data.bed_db))
	if data.rain:
		vision.ambient = RAIN_AMBIENT
		vision.masking = RAIN_MASKING
		var layer := CanvasLayer.new()
		layer.layer = 2
		add_child(layer)
		var rain := RainLayer.new()
		layer.add_child(rain)
	else:
		var drift := DriftLayer.new()
		add_child(drift)
		drift.setup(data.theme)


## 일시정지 메뉴 (멈춘 동안에도 돌아가는 층)과 휴대폰 화면 단추
func _setup_pause() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	pause_menu = PauseMenu.new()
	pause_menu.stage = self
	layer.add_child(pause_menu)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 7
	add_child(touch_layer)
	touch_layer.add_child(TouchControls.new())


func _spawn_checkpoints() -> void:
	for e in map.entities_with("C"):
		var cp := Checkpoint.new()
		cp.index = checkpoints.size()
		cp.position = map.cell_feet(e["cell"])
		entities.add_child(cp)
		checkpoints.append(cp)
	# 이어하기: 저장된 장승부터
	var saved := Game.resume_checkpoint
	if saved >= 0 and saved < checkpoints.size():
		checkpoints[saved].activate(false)


func _spawn_players() -> void:
	var p: Player = SWORDSMAN_SCENE.instantiate()
	p.player_index = 0
	p.input = Controls.slot(0)
	players_root.add_child(p)
	p.global_position = respawn_point
	p.last_safe_position = p.global_position
	players.append(p)
	# 메뉴에서 이미 2P 가 들어와 있었으면 함께 시작
	if Controls.slot(1).active:
		add_second_player(Controls.slot(1), false)


# ---------------------------------------------------------------- 2인 협동

func _on_join_requested(kind: String, device: int) -> void:
	if players.size() > 1 or get_tree().paused or _respawn_timer > 0.0:
		return
	add_second_player(Controls.join_slot(kind, device), true)


## 2P(무녀)가 들어온다. 1P 곁에 방울 소리와 함께 나타난다.
func add_second_player(slot: InputSlot, loud: bool) -> void:
	var lead := players[0]
	var p: Player = MIKO_SCENE.instantiate()
	p.player_index = 1
	p.input = slot
	players_root.add_child(p)
	p.global_position = _spot_beside(lead)
	p.last_safe_position = lead.last_safe_position
	p.facing = lead.facing
	players.append(p)
	if loud:
		p.make_noise(8.0, 0.9, 0.2, "bell_2p", -4.0)
		_spawn_enemies(true)
	Game.on_coop_changed(true)


## 2P 가 나간다 (일시정지 메뉴에서). 늘어난 적은 그대로 둔다.
func remove_second_player() -> void:
	if players.size() < 2:
		return
	var p := players[1]
	players.remove_at(1)
	if SoundVision.current:
		var c := p.color()
		c.a = 0.8
		SoundVision.current.ghosts.snapshot(p.sprite, c, 1.0)
	p.queue_free()
	Controls.leave_slot()
	Game.on_coop_changed(false)
	if players[0].downed:
		_respawn_timer = RESPAWN_DELAY


## 앞선 사람 바로 뒤쪽. 벽 속이면 그 자리에.
func _spot_beside(lead: Player) -> Vector2:
	var spot := lead.global_position + Vector2(-14.0 * lead.facing, 0.0)
	var c := map.cell_of(spot + Vector2(0.0, -8.0))
	if map.is_solid(c.x, c.y) or map.is_solid(c.x, c.y - 1):
		return lead.global_position
	return spot


## 한 화면에 둘이 다 들어오지 않을 만큼 멀어지면 뒤처진 쪽(쓰러진 쪽)을 앞사람 곁으로 데려온다.
func _keep_together() -> void:
	if players.size() < 2 or _respawn_timer > 0.0:
		return
	var a := players[0]
	var b := players[1]
	if a.downed and b.downed:
		return
	var d := b.global_position - a.global_position
	if absf(d.x) < APART_X and absf(d.y) < APART_Y:
		return
	# 앞사람: 서 있는 쪽. 둘 다 서 있으면 목적지에 더 가까운 쪽.
	var lead := a
	if a.downed or (not b.downed and _goal_distance(b) < _goal_distance(a)):
		lead = b
	var lag := b if lead == a else a
	# 앞사람이 공중에 있으면 땅을 밟을 때까지 기다린다
	if not lead.is_on_floor():
		return
	if SoundVision.current:
		var c := lag.color()
		c.a = 0.7
		SoundVision.current.ghosts.snapshot(lag.sprite, c, 0.8)
	lag.teleport_to(_spot_beside(lead))
	lag.last_safe_position = lead.last_safe_position
	lag.make_noise(3.0, 0.6, 0.0, "fan", -10.0)


func _goal_distance(p: Player) -> float:
	return goal_steps_at(p.global_position)


## 그 자리에서 출구(없으면 대왕 요괴의 자리)까지 빈 칸을 따라가는 걸음 수. 길이 없는 칸이면 곧은 거리를 칸으로.
func goal_steps_at(world_pos: Vector2) -> float:
	var c := map.cell_of(world_pos + Vector2(0.0, -4.0))
	if map.in_bounds(c) and not _goal_steps.is_empty():
		var steps := _goal_steps[c.y * map.width + c.x]
		if steps >= 0:
			return float(steps)
	return world_pos.distance_to(goal_point) / LevelMap.TILE


## 쓰러진 동료 곁에서 막기를 누르고 있으면 일으켜 세운다.
func _update_revive(delta: float) -> void:
	if players.size() < 2:
		return
	for p in players:
		if not p.downed:
			continue
		var helper := players[1] if p == players[0] else players[0]
		var near := not helper.downed and helper.global_position.distance_to(p.global_position) < REVIVE_RANGE
		if near and helper.input.pressed("block"):
			p.revive_progress = minf(1.0, p.revive_progress + delta / REVIVE_TIME)
			if p.revive_progress >= 1.0:
				p.revive(2)
		else:
			p.revive_progress = maxf(0.0, p.revive_progress - delta * 0.5)


## 부활을 도울 수 있는 거리에 있나 (표시용)
func can_help(downed_player: Player) -> bool:
	for p in players:
		if p != downed_player and not p.downed and p.global_position.distance_to(downed_player.global_position) < REVIVE_RANGE:
			return true
	return false


## 이어하기: 저장 전에 쓰러뜨린 요괴는 죽인 것으로 쳐서 다시 세우지 않는다
func _restore_kills() -> void:
	if not keeps_record:
		return
	for id in Game.stage_kills:
		killed[id] = true


## 맵에 적힌 적을 세운다. 이미 죽였거나 이미 서 있는 적은 건너뛴다.
## 도중에 2P 가 들어와 늘어나는 적(only_off_screen)은 화면 밖에서만 생긴다.
func _spawn_enemies(only_off_screen := false) -> void:
	var coop := players.size() > 1
	var id := 0
	for e in map.entities:
		var code: String = e["code"]
		var lower := code.to_lower()
		if not ENEMY_SCENES.has(lower):
			continue
		var my_id := id
		id += 1
		if code != lower and not coop:
			continue
		if killed.has(my_id) or _alive.has(my_id):
			continue
		var pos := map.cell_feet(e["cell"])
		if only_off_screen and _on_screen(pos, 48.0):
			continue
		var enemy: Enemy = ENEMY_SCENES[lower].instantiate()
		enemy.spawn_id = my_id
		enemy.position = pos
		_apply_post(enemy, e["cell"])
		entities.add_child(enemy)
		_alive[my_id] = enemy


## 적 바로 옆 칸에 < 나 > 가 있으면 그쪽을 보고 제자리에 선 보초다.
func _apply_post(enemy: Enemy, cell: Vector2i) -> void:
	for e in map.entities:
		var c: Vector2i = e["cell"]
		if c.y != cell.y or absi(c.x - cell.x) != 1:
			continue
		if e["code"] == ">":
			enemy.facing = 1
			enemy.patrol_range = 0.0
		elif e["code"] == "<":
			enemy.facing = -1
			enemy.patrol_range = 0.0


func on_enemy_killed(e: Enemy) -> void:
	if e.spawn_id < 0:
		return   # 대왕 요괴와 그가 불러낸 호위는 맵의 요괴로 세지 않는다
	killed[e.spawn_id] = true
	_alive.erase(e.spawn_id)
	if keeps_record:
		Game.on_enemy_killed(e.spawn_id)


## 대왕 요괴를 쓰러뜨렸다
func on_boss_defeated() -> void:
	if keeps_record:
		Game.on_boss_down()


## 아직 남은 요괴 수. 이것이 0 이 되어야 출구가 열리고 정수를 마실 수 있다.
## 대왕 요괴는 쓰러뜨리기 전까지 하나로 센다 (불러낸 호위는 세지 않는다).
func remaining_enemies() -> int:
	var n := 0
	for e in _alive.values():
		if is_instance_valid(e) and (e as Enemy).state != Enemy.State.DEAD:
			n += 1
	if boss and boss.is_threat():
		n += 1
	return n


# ---------------------------------------------------------------- 장승과 다시 시작

func set_checkpoint(cp: Checkpoint, loud: bool) -> void:
	checkpoint_index = cp.index
	respawn_point = cp.global_position + Vector2(-12.0, 0.0)
	if loud:
		# 장승이 울리면 서 있는 사람은 기운을 되찾고, 쓰러진 사람도 장승 앞에서 일어난다
		var i := 0
		for p in players:
			if p.downed:
				p.respawn_at(respawn_point + Vector2(i * 14.0, 0.0))
			else:
				p.heal_full()
			i += 1
		Game.on_checkpoint(cp.index)


func on_player_downed(_p: Player) -> void:
	for p in players:
		if not p.downed:
			return
	_respawn_timer = RESPAWN_DELAY


func _respawn_all() -> void:
	var i := 0
	for p in players:
		p.respawn_at(respawn_point + Vector2(i * 14.0, 0.0))
		i += 1
	for e in _alive.values():
		if is_instance_valid(e):
			(e as Enemy).reset_to_home()
	camera.snap_to_target()
	Game.on_respawn()
	respawned.emit()


## 출구에 닿았거나 정수를 마셔 넘어가는 중인가 (그동안은 멈출 수 없다)
func is_leaving() -> bool:
	return _leaving > 0.0 or _ending > 0.0


## 정수를 마셨다: 화면이 하얗게 밝아진 뒤 끝 이야기로
func drink_essence() -> void:
	if _ending > 0.0:
		return
	_ending = ENDING_TIME
	hud.fade_color = ENDING_FADE
	for p in players:
		p.control_lock = ENDING_TIME + 1.0
		p.cancel_actions()


## 출구에 닿았다: 어두워진 뒤 다음 마당으로
func clear_stage() -> void:
	if _leaving > 0.0:
		return
	_leaving = LEAVE_TIME
	for p in players:
		p.control_lock = LEAVE_TIME + 1.0
	Sfx.play("checkpoint_bell", -10.0, 0.8, "SFX")


func _physics_process(delta: float) -> void:
	if map == null:
		return
	var bottom := map.pixel_size().y + TILE * 3
	for p in players:
		if p.global_position.y > bottom:
			p.return_to_safe_ground()
	_keep_together()
	_update_revive(delta)
	_update_fade(delta)


## 모두 쓰러지면 어두워졌다가 장승 앞에서 다시 밝아진다. 출구에 닿아도 어두워진다. 정수를 마시면 하얗게 밝아진다.
func _update_fade(delta: float) -> void:
	if _ending > 0.0:
		_ending -= delta
		hud.fade = clampf(1.0 - _ending / ENDING_TIME, 0.0, 1.0)
		if _ending <= 0.0:
			Game.drink_essence()
		return
	if _leaving > 0.0:
		_leaving -= delta
		hud.fade = clampf(1.0 - _leaving / LEAVE_TIME, 0.0, 1.0)
		if _leaving <= 0.0:
			Game.on_stage_cleared()
		return
	if _respawn_timer > 0.0:
		_respawn_timer -= delta
		hud.fade = clampf(1.0 - (_respawn_timer - 0.2) / 0.6, 0.0, 1.0)
		if _respawn_timer <= 0.0:
			_respawn_all()
			_fade_in = 0.6
	elif _fade_in > 0.0:
		_fade_in = maxf(0.0, _fade_in - delta)
		hud.fade = minf(_fade_in / 0.6, 1.0)


# ---------------------------------------------------------------- 지형 질문

## 발이 가시 칸에 들어갔나 (가시는 칸 아래쪽 절반에 있다)
func spike_at(feet: Vector2) -> bool:
	var c := map.cell_of(feet + Vector2(0.0, -1.0))
	if not spike_cells.has(c):
		return false
	return feet.y - c.y * TILE >= 9.0


## 돌아와도 되는 땅인가 (가시 바로 옆은 안 된다)
func is_safe_spot(feet: Vector2) -> bool:
	var c := map.cell_of(feet + Vector2(0.0, -1.0))
	for dx in range(-2, 3):
		if spike_cells.has(Vector2i(c.x + dx, c.y)):
			return false
	return map.is_solid(c.x, c.y + 1) or map.is_oneway(c.x, c.y + 1)


func _on_screen(pos: Vector2, margin: float) -> bool:
	var half := get_viewport_rect().size * 0.5 + Vector2(margin, margin)
	var d := (pos - camera.get_screen_center_position()).abs()
	return d.x < half.x and d.y < half.y


## 카메라가 잡을 대상: 서 있는 사람들 (모두 쓰러지면 모두)
func camera_targets() -> Array[Player]:
	var standing: Array[Player] = []
	for p in players:
		if not p.downed:
			standing.append(p)
	return standing if not standing.is_empty() else players
