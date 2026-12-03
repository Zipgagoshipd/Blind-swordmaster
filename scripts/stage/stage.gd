class_name Stage
extends Node2D
## 스테이지 한 판: 맵을 읽어 지형을 만들고 플레이어와 적, 장승, 환경 소리를 세운다.
## 모두 쓰러지면 마지막 장승에서 다시 시작한다. 죽인 적은 되살아나지 않는다.

const TILE := LevelMap.TILE
const SWORDSMAN_SCENE := preload("res://scenes/player/swordsman.tscn")

## 맵 글자 → 환경 소리 종류
const AMBIENT_CODES := {"w": "chime", "o": "drip", "s": "stream", "t": "thunder"}

## 맵 글자 → 적. 대문자로 적으면 2인 협동일 때만 나온다.
const ENEMY_SCENES := {
	"b": preload("res://scenes/enemy/bandit.tscn"),
	"a": preload("res://scenes/enemy/assassin.tscn"),
	"m": preload("res://scenes/enemy/mimic.tscn"),
	"d": preload("res://scenes/enemy/drum_yokai.tscn"),
}

const RESPAWN_DELAY := 1.8

static var current: Stage

@export var data: StageData

var map: LevelMap
var players: Array[Player] = []
var start_cell := Vector2i.ZERO
var spike_cells := {}
var checkpoints: Array[Checkpoint] = []
var checkpoint_index := -1
var respawn_point := Vector2.ZERO
var killed := {}                ## 죽인 적의 spawn_id
var _alive := {}                ## spawn_id → 살아 있는 적
var _respawn_timer := 0.0
var _fade_in := 0.0

@onready var backdrop: Node2D = $Backdrop
@onready var terrain: TileMapLayer = $Terrain
@onready var platforms: TileMapLayer = $Platforms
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
	map = LevelMap.load_file(data.map_path)
	if map == null:
		return
	vision.setup(map)
	_build_level()
	_spawn_ambient()
	_spawn_spikes()
	_spawn_checkpoints()
	_spawn_players()
	_spawn_enemies()
	camera.setup(self, map)
	Game.on_stage_ready(self)


func _build_level() -> void:
	var ts := LevelBuilder.make_tileset(data.theme)
	terrain.tile_set = ts
	platforms.tile_set = ts
	LevelBuilder.paint_terrain(terrain, map)
	LevelBuilder.paint_platforms(platforms, map)
	LevelBuilder.build_collision(collision, map)
	LevelBuilder.build_platforms(platform_body, map)
	var starts := map.entities_with("P")
	if not starts.is_empty():
		start_cell = starts[0]["cell"]
	respawn_point = map.cell_feet(start_cell)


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


## 맵에 적힌 적을 세운다. 이미 죽였거나 이미 서 있는 적은 건너뛴다.
func _spawn_enemies() -> void:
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
		# 2P 가 도중에 들어와서 늘어나는 적은 화면 밖에서만 생긴다
		if code != lower and _on_screen(pos, 48.0):
			continue
		var enemy: Enemy = ENEMY_SCENES[lower].instantiate()
		enemy.spawn_id = my_id
		enemy.position = pos
		entities.add_child(enemy)
		_alive[my_id] = enemy


func on_enemy_killed(e: Enemy, quiet: bool) -> void:
	killed[e.spawn_id] = true
	_alive.erase(e.spawn_id)
	Game.on_enemy_killed(quiet)


# ---------------------------------------------------------------- 장승과 다시 시작

func set_checkpoint(cp: Checkpoint, loud: bool) -> void:
	checkpoint_index = cp.index
	respawn_point = cp.global_position + Vector2(-12.0, 0.0)
	if loud:
		for p in players:
			if not p.downed:
				p.heal_full()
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


func _physics_process(delta: float) -> void:
	if map == null:
		return
	var bottom := map.pixel_size().y + TILE * 3
	for p in players:
		if p.global_position.y > bottom:
			p.return_to_safe_ground()
	_update_fade(delta)


## 모두 쓰러지면 어두워졌다가 장승 앞에서 다시 밝아진다.
func _update_fade(delta: float) -> void:
	if _respawn_timer > 0.0:
		_respawn_timer -= delta
		hud.fade = clampf(1.0 - (_respawn_timer - 0.2) / 0.6, 0.0, 1.0)
		if _respawn_timer <= 0.0:
			_respawn_all()
			_fade_in = 0.6
	elif _fade_in > 0.0:
		_fade_in = maxf(0.0, _fade_in - delta)
		hud.fade = _fade_in / 0.6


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


## 카메라가 잡을 대상
func camera_targets() -> Array[Player]:
	return players
