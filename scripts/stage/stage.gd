class_name Stage
extends Node2D
## 스테이지 한 판: 맵을 읽어 지형을 만들고 플레이어를 세운다.

const TILE := LevelMap.TILE
const SWORDSMAN_SCENE := preload("res://scenes/player/swordsman.tscn")

static var current: Stage

@export var data: StageData

var map: LevelMap
var players: Array[Player] = []
var start_cell := Vector2i.ZERO

@onready var backdrop: Node2D = $Backdrop
@onready var terrain: TileMapLayer = $Terrain
@onready var platforms: TileMapLayer = $Platforms
@onready var collision: StaticBody2D = $Collision
@onready var platform_body: StaticBody2D = $PlatformBody
@onready var entities: Node2D = $Entities
@onready var players_root: Node2D = $Players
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
	_build_level()
	_spawn_players()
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


func _spawn_players() -> void:
	var p: Player = SWORDSMAN_SCENE.instantiate()
	p.player_index = 0
	p.input = Controls.slot(0)
	players_root.add_child(p)
	p.global_position = map.cell_feet(start_cell)
	p.last_safe_position = p.global_position
	players.append(p)


## 카메라가 잡을 대상
func camera_targets() -> Array[Player]:
	return players


func _physics_process(_delta: float) -> void:
	if map == null:
		return
	var bottom := map.pixel_size().y + TILE * 3
	for p in players:
		if p.global_position.y > bottom:
			p.return_to_safe_ground()
