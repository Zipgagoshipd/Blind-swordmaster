class_name InkShot
extends Node2D
## 소리로만 보이는 이야기 장면의 무대. 처음 화면처럼 바닥만 있는 작은 맵을 깔고,
## 소리가 닿을 때만 땅과 먼 배경, 소품이 먹선으로 드러난다. 인물은 cast 아래에 둔다.

const GROUND_Y := 160.0     ## 땅 윗면 (인물의 발바닥 높이)

var map: LevelMap

@onready var vision: SoundVision = $Vision
@onready var terrain: InkTerrain = $Terrain
@onready var far: FarLayers = $Far
@onready var backdrop: Node2D = $Backdrop
@onready var cast: Node2D = $Cast


## theme 의 무대를 cells 칸 너비로 깐다 (한 칸 16 픽셀, 높이 12 칸)
func setup(theme: String, cells: int, bed := "wind_loop") -> void:
	var rows := PackedStringArray()
	for y in 10:
		rows.append(".".repeat(cells))
	for y in 2:
		rows.append("#".repeat(cells))
	map = LevelMap.from_rows(rows)
	vision.setup(map)
	terrain.setup(map, theme)
	far.setup(theme, Vector2(160, 90))
	LevelBuilder.place_props(backdrop, map, theme)
	var drift := DriftLayer.new()
	add_child(drift)
	drift.setup(theme)
	add_child(PostFx.new())
	if bed != "":
		add_child(Sfx.make_bed(bed, -20.0))


## 소리 하나: 둘레가 드러난다 (radius 는 칸 수)
func sound(pos: Vector2, radius: float, ch := SoundVision.Ch.P1, strength := 1.0) -> void:
	vision.emit(pos, ch, radius, strength, 0.0, null, true)
